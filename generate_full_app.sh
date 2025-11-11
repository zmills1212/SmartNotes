#!/bin/bash
set -e

echo "================================"
echo "Smart Notes - Full Installation"
echo "================================"
echo ""
echo "Creating all server files..."

# Create server environment config
cat > server/src/config/env.js << 'EOF'
require('dotenv').config();

module.exports = {
  NODE_ENV: process.env.NODE_ENV || 'development',
  PORT: parseInt(process.env.PORT, 10) || 4000,
  DATABASE_URL: process.env.DATABASE_URL,
  JWT_SECRET: process.env.JWT_SECRET || 'dev-secret-change-me',
  JWT_REFRESH_SECRET: process.env.JWT_REFRESH_SECRET || 'dev-refresh-secret',
  JWT_EXPIRATION: process.env.JWT_EXPIRATION || '1h',
  JWT_REFRESH_EXPIRATION: process.env.JWT_REFRESH_EXPIRATION || '7d',
  RP_NAME: process.env.RP_NAME || 'Smart Notes',
  RP_ID: process.env.RP_ID || 'localhost',
  ORIGIN: process.env.ORIGIN || 'http://localhost:4000',
  OPENAI_API_KEY: process.env.OPENAI_API_KEY,
  CLIENT_URL: process.env.CLIENT_URL || 'http://localhost:4000'
};
EOF

echo "✓ Environment config created"

# Create authentication controller
cat > server/src/controllers/authController.js << 'EOF'
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const db = require('../config/database');
const config = require('../config/env');

exports.register = async (req, res) => {
  try {
    const { email, password, hasPassphrase, passphraseHint } = req.body;

    if (!email || !password) {
      return res.status(400).json({ error: 'Email and password required' });
    }

    const existingUser = await db('users').where({ email }).first();
    if (existingUser) {
      return res.status(409).json({ error: 'Email already registered' });
    }

    const passwordHash = await bcrypt.hash(password, 10);

    const [user] = await db('users')
      .insert({
        email,
        password_hash: passwordHash,
        has_passphrase: hasPassphrase || false,
        passphrase_hint: passphraseHint || null
      })
      .returning(['id', 'email', 'has_passphrase', 'passphrase_hint']);

    const token = jwt.sign({ userId: user.id }, config.JWT_SECRET, {
      expiresIn: config.JWT_EXPIRATION
    });

    const refreshToken = jwt.sign({ userId: user.id }, config.JWT_REFRESH_SECRET, {
      expiresIn: config.JWT_REFRESH_EXPIRATION
    });

    res.status(201).json({
      user: {
        id: user.id,
        email: user.email,
        hasPassphrase: user.has_passphrase,
        passphraseHint: user.passphrase_hint
      },
      token,
      refreshToken
    });
  } catch (error) {
    console.error('Registration error:', error);
    res.status(500).json({ error: 'Registration failed' });
  }
};

exports.login = async (req, res) => {
  try {
    const { email, password } = req.body;

    if (!email || !password) {
      return res.status(400).json({ error: 'Email and password required' });
    }

    const user = await db('users').where({ email }).first();
    if (!user) {
      return res.status(401).json({ error: 'Invalid credentials' });
    }

    const validPassword = await bcrypt.compare(password, user.password_hash);
    if (!validPassword) {
      return res.status(401).json({ error: 'Invalid credentials' });
    }

    const token = jwt.sign({ userId: user.id }, config.JWT_SECRET, {
      expiresIn: config.JWT_EXPIRATION
    });

    const refreshToken = jwt.sign({ userId: user.id }, config.JWT_REFRESH_SECRET, {
      expiresIn: config.JWT_REFRESH_EXPIRATION
    });

    res.json({
      user: {
        id: user.id,
        email: user.email,
        hasPassphrase: user.has_passphrase,
        passphraseHint: user.passphrase_hint
      },
      token,
      refreshToken
    });
  } catch (error) {
    console.error('Login error:', error);
    res.status(500).json({ error: 'Login failed' });
  }
};
EOF

echo "✓ Auth controller created"

# Create notes controller
cat > server/src/controllers/notesController.js << 'EOF'
const db = require('../config/database');

exports.createNote = async (req, res) => {
  try {
    const { title, content, contentEncrypted, encryptionMeta, sensitiveKeywords, isSensitive } = req.body;
    const userId = req.user.userId;

    const [note] = await db('notes')
      .insert({
        user_id: userId,
        title: title || 'Untitled',
        content,
        content_encrypted: contentEncrypted || false,
        encryption_meta: encryptionMeta ? JSON.stringify(encryptionMeta) : null,
        sensitive_keywords: JSON.stringify(sensitiveKeywords || []),
        is_sensitive: isSensitive || false
      })
      .returning('*');

    res.status(201).json(note);
  } catch (error) {
    console.error('Create note error:', error);
    res.status(500).json({ error: 'Failed to create note' });
  }
};

exports.getNotes = async (req, res) => {
  try {
    const userId = req.user.userId;
    const notes = await db('notes')
      .where({ user_id: userId })
      .orderBy('created_at', 'desc');

    res.json(notes);
  } catch (error) {
    console.error('Get notes error:', error);
    res.status(500).json({ error: 'Failed to fetch notes' });
  }
};

exports.getNote = async (req, res) => {
  try {
    const { id } = req.params;
    const userId = req.user.userId;

    const note = await db('notes')
      .where({ id, user_id: userId })
      .first();

    if (!note) {
      return res.status(404).json({ error: 'Note not found' });
    }

    res.json(note);
  } catch (error) {
    console.error('Get note error:', error);
    res.status(500).json({ error: 'Failed to fetch note' });
  }
};

exports.updateNote = async (req, res) => {
  try {
    const { id } = req.params;
    const userId = req.user.userId;
    const { title, content, contentEncrypted, encryptionMeta, sensitiveKeywords, isSensitive } = req.body;

    const [note] = await db('notes')
      .where({ id, user_id: userId })
      .update({
        title,
        content,
        content_encrypted: contentEncrypted,
        encryption_meta: encryptionMeta ? JSON.stringify(encryptionMeta) : null,
        sensitive_keywords: JSON.stringify(sensitiveKeywords || []),
        is_sensitive: isSensitive,
        updated_at: db.fn.now()
      })
      .returning('*');

    if (!note) {
      return res.status(404).json({ error: 'Note not found' });
    }

    res.json(note);
  } catch (error) {
    console.error('Update note error:', error);
    res.status(500).json({ error: 'Failed to update note' });
  }
};

exports.deleteNote = async (req, res) => {
  try {
    const { id } = req.params;
    const userId = req.user.userId;

    const deleted = await db('notes')
      .where({ id, user_id: userId })
      .del();

    if (!deleted) {
      return res.status(404).json({ error: 'Note not found' });
    }

    res.status(204).send();
  } catch (error) {
    console.error('Delete note error:', error);
    res.status(500).json({ error: 'Failed to delete note' });
  }
};
EOF

echo "✓ Notes controller created"

# Create authentication middleware
cat > server/src/middleware/auth.js << 'EOF'
const jwt = require('jsonwebtoken');
const config = require('../config/env');

exports.authenticate = (req, res, next) => {
  try {
    const authHeader = req.headers.authorization;
    
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      return res.status(401).json({ error: 'No token provided' });
    }

    const token = authHeader.substring(7);
    const decoded = jwt.verify(token, config.JWT_SECRET);
    req.user = decoded;
    next();
  } catch (error) {
    return res.status(401).json({ error: 'Invalid token' });
  }
};
EOF

echo "✓ Auth middleware created"

# Create routes
cat > server/src/routes/auth.js << 'EOF'
const express = require('express');
const router = express.Router();
const authController = require('../controllers/authController');

router.post('/register', authController.register);
router.post('/login', authController.login);

module.exports = router;
EOF

cat > server/src/routes/notes.js << 'EOF'
const express = require('express');
const router = express.Router();
const notesController = require('../controllers/notesController');
const { authenticate } = require('../middleware/auth');

router.use(authenticate);

router.post('/', notesController.createNote);
router.get('/', notesController.getNotes);
router.get('/:id', notesController.getNote);
router.put('/:id', notesController.updateNote);
router.delete('/:id', notesController.deleteNote);

module.exports = router;
EOF

echo "✓ Routes created"

# Update server.js with full app
cat > server/src/server.js << 'EOF'
require('dotenv').config();
const express = require('express');
const cors = require('cors');
const path = require('path');
const authRoutes = require('./routes/auth');
const notesRoutes = require('./routes/notes');
const config = require('./config/env');

const app = express();
const PORT = config.PORT;

// Middleware
app.use(cors());
app.use(express.json({ limit: '10mb' }));
app.use(express.urlencoded({ extended: true }));

// API Routes
app.use('/api/auth', authRoutes);
app.use('/api/notes', notesRoutes);

// Health check
app.get('/api/health', (req, res) => {
  res.json({ status: 'ok', timestamp: new Date().toISOString() });
});

// Serve static files
if (process.env.NODE_ENV === 'production' || process.env.NODE_ENV === 'development') {
  app.use(express.static(path.join(__dirname, '../../client/dist')));
  
  app.get('*', (req, res) => {
    res.sendFile(path.join(__dirname, '../../client/dist/index.html'));
  });
}

// Error handler
app.use((err, req, res, next) => {
  console.error(err.stack);
  res.status(500).json({ error: 'Something went wrong!' });
});

// Start server
app.listen(PORT, () => {
  console.log(\`Smart Notes API running on port \${PORT}\`);
  console.log(\`Environment: \${config.NODE_ENV}\`);
});

module.exports = app;
EOF

echo "✓ Server updated"

echo ""
echo "Creating client files..."

# Create client services
cat > client/src/services/api.js << 'EOF'
import axios from 'axios';

const API_BASE_URL = '/api';

const api = axios.create({
  baseURL: API_BASE_URL,
  headers: {
    'Content-Type': 'application/json',
  },
});

api.interceptors.request.use((config) => {
  const token = localStorage.getItem('token');
  if (token) {
    config.headers.Authorization = \`Bearer \${token}\`;
  }
  return config;
});

export const authAPI = {
  register: (data) => api.post('/auth/register', data),
  login: (data) => api.post('/auth/login', data),
};

export const notesAPI = {
  getAll: () => api.get('/notes'),
  getOne: (id) => api.get(\`/notes/\${id}\`),
  create: (data) => api.post('/notes', data),
  update: (id, data) => api.put(\`/notes/\${id}\`, data),
  delete: (id) => api.delete(\`/notes/\${id}\`),
};

export default api;
EOF

echo "✓ API service created"

# Create AuthContext
cat > client/src/contexts/AuthContext.jsx << 'EOF'
import React, { createContext, useState, useContext, useEffect } from 'react';
import { authAPI } from '../services/api';

const AuthContext = createContext(null);

export const AuthProvider = ({ children }) => {
  const [user, setUser] = useState(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    const token = localStorage.getItem('token');
    const savedUser = localStorage.getItem('user');
    if (token && savedUser) {
      setUser(JSON.parse(savedUser));
    }
    setLoading(false);
  }, []);

  const login = async (email, password) => {
    const response = await authAPI.login({ email, password });
    const { user, token, refreshToken } = response.data;
    localStorage.setItem('token', token);
    localStorage.setItem('refreshToken', refreshToken);
    localStorage.setItem('user', JSON.stringify(user));
    setUser(user);
    return user;
  };

  const register = async (email, password, hasPassphrase, passphraseHint) => {
    const response = await authAPI.register({ 
      email, 
      password, 
      hasPassphrase, 
      passphraseHint 
    });
    const { user, token, refreshToken } = response.data;
    localStorage.setItem('token', token);
    localStorage.setItem('refreshToken', refreshToken);
    localStorage.setItem('user', JSON.stringify(user));
    setUser(user);
    return user;
  };

  const logout = () => {
    localStorage.removeItem('token');
    localStorage.removeItem('refreshToken');
    localStorage.removeItem('user');
    setUser(null);
  };

  return (
    <AuthContext.Provider value={{ user, login, register, logout, loading }}>
      {children}
    </AuthContext.Provider>
  );
};

export const useAuth = () => {
  const context = useContext(AuthContext);
  if (!context) {
    throw new Error('useAuth must be used within AuthProvider');
  }
  return context;
};
EOF

echo "✓ Auth context created"

# Create Login page
cat > client/src/pages/Login.jsx << 'EOF'
import React, { useState } from 'react';
import { useAuth } from '../contexts/AuthContext';
import { useNavigate } from 'react-router-dom';

function Login() {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');
  const [isLogin, setIsLogin] = useState(true);
  const { login, register } = useAuth();
  const navigate = useNavigate();

  const handleSubmit = async (e) => {
    e.preventDefault();
    setError('');
    
    try {
      if (isLogin) {
        await login(email, password);
      } else {
        await register(email, password, false, '');
      }
      navigate('/notes');
    } catch (err) {
      setError(err.response?.data?.error || 'Authentication failed');
    }
  };

  return (
    <div style={styles.container}>
      <div style={styles.card}>
        <h1 style={styles.title}>Smart Notes</h1>
        <h2 style={styles.subtitle}>{isLogin ? 'Login' : 'Register'}</h2>
        
        <form onSubmit={handleSubmit} style={styles.form}>
          <input
            type="email"
            placeholder="Email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            style={styles.input}
            required
          />
          <input
            type="password"
            placeholder="Password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            style={styles.input}
            required
          />
          
          {error && <div style={styles.error}>{error}</div>}
          
          <button type="submit" style={styles.button}>
            {isLogin ? 'Login' : 'Register'}
          </button>
        </form>
        
        <button 
          onClick={() => setIsLogin(!isLogin)} 
          style={styles.toggleButton}
        >
          {isLogin ? 'Need an account? Register' : 'Have an account? Login'}
        </button>
      </div>
    </div>
  );
}

const styles = {
  container: {
    display: 'flex',
    justifyContent: 'center',
    alignItems: 'center',
    minHeight: '100vh',
    backgroundColor: '#f5f5f5',
  },
  card: {
    backgroundColor: 'white',
    padding: '40px',
    borderRadius: '8px',
    boxShadow: '0 2px 10px rgba(0,0,0,0.1)',
    width: '100%',
    maxWidth: '400px',
  },
  title: {
    textAlign: 'center',
    color: '#333',
    marginBottom: '10px',
  },
  subtitle: {
    textAlign: 'center',
    color: '#666',
    marginBottom: '30px',
  },
  form: {
    display: 'flex',
    flexDirection: 'column',
    gap: '15px',
  },
  input: {
    padding: '12px',
    border: '1px solid #ddd',
    borderRadius: '4px',
    fontSize: '16px',
  },
  button: {
    padding: '12px',
    backgroundColor: '#007bff',
    color: 'white',
    border: 'none',
    borderRadius: '4px',
    fontSize: '16px',
    cursor: 'pointer',
  },
  toggleButton: {
    marginTop: '20px',
    padding: '8px',
    background: 'none',
    border: 'none',
    color: '#007bff',
    cursor: 'pointer',
    fontSize: '14px',
  },
  error: {
    color: 'red',
    fontSize: '14px',
    textAlign: 'center',
  },
};

export default Login;
EOF

echo "✓ Login page created"

# Create Notes page
cat > client/src/pages/Notes.jsx << 'EOF'
import React, { useState, useEffect } from 'react';
import { useAuth } from '../contexts/AuthContext';
import { notesAPI } from '../services/api';
import { useNavigate } from 'react-router-dom';

function Notes() {
  const [notes, setNotes] = useState([]);
  const [newNote, setNewNote] = useState('');
  const [title, setTitle] = useState('');
  const { user, logout } = useAuth();
  const navigate = useNavigate();

  useEffect(() => {
    loadNotes();
  }, []);

  const loadNotes = async () => {
    try {
      const response = await notesAPI.getAll();
      setNotes(response.data);
    } catch (error) {
      console.error('Failed to load notes:', error);
    }
  };

  const createNote = async (e) => {
    e.preventDefault();
    if (!newNote.trim()) return;

    try {
      await notesAPI.create({
        title: title || 'Untitled',
        content: newNote,
        contentEncrypted: false,
        isSensitive: false,
      });
      setNewNote('');
      setTitle('');
      loadNotes();
    } catch (error) {
      console.error('Failed to create note:', error);
    }
  };

  const deleteNote = async (id) => {
    try {
      await notesAPI.delete(id);
      loadNotes();
    } catch (error) {
      console.error('Failed to delete note:', error);
    }
  };

  const handleLogout = () => {
    logout();
    navigate('/');
  };

  return (
    <div style={styles.container}>
      <header style={styles.header}>
        <h1>Smart Notes</h1>
        <div style={styles.userInfo}>
          <span>{user?.email}</span>
          <button onClick={handleLogout} style={styles.logoutButton}>
            Logout
          </button>
        </div>
      </header>

      <div style={styles.content}>
        <div style={styles.createSection}>
          <h2>Create New Note</h2>
          <form onSubmit={createNote} style={styles.form}>
            <input
              type="text"
              placeholder="Title (optional)"
              value={title}
              onChange={(e) => setTitle(e.target.value)}
              style={styles.input}
            />
            <textarea
              placeholder="Write your note..."
              value={newNote}
              onChange={(e) => setNewNote(e.target.value)}
              style={styles.textarea}
              rows="4"
            />
            <button type="submit" style={styles.createButton}>
              Create Note
            </button>
          </form>
        </div>

        <div style={styles.notesSection}>
          <h2>Your Notes ({notes.length})</h2>
          <div style={styles.notesList}>
            {notes.length === 0 ? (
              <p style={styles.emptyState}>No notes yet. Create your first note above!</p>
            ) : (
              notes.map((note) => (
                <div key={note.id} style={styles.noteCard}>
                  <h3 style={styles.noteTitle}>{note.title}</h3>
                  <p style={styles.noteContent}>{note.content}</p>
                  <div style={styles.noteFooter}>
                    <span style={styles.noteDate}>
                      {new Date(note.created_at).toLocaleDateString()}
                    </span>
                    <button
                      onClick={() => deleteNote(note.id)}
                      style={styles.deleteButton}
                    >
                      Delete
                    </button>
                  </div>
                </div>
              ))
            )}
          </div>
        </div>
      </div>
    </div>
  );
}

const styles = {
  container: {
    minHeight: '100vh',
    backgroundColor: '#f5f5f5',
  },
  header: {
    backgroundColor: 'white',
    padding: '20px 40px',
    boxShadow: '0 2px 4px rgba(0,0,0,0.1)',
    display: 'flex',
    justifyContent: 'space-between',
    alignItems: 'center',
  },
  userInfo: {
    display: 'flex',
    gap: '20px',
    alignItems: 'center',
  },
  logoutButton: {
    padding: '8px 16px',
    backgroundColor: '#dc3545',
    color: 'white',
    border: 'none',
    borderRadius: '4px',
    cursor: 'pointer',
  },
  content: {
    maxWidth: '1200px',
    margin: '0 auto',
    padding: '40px 20px',
  },
  createSection: {
    backgroundColor: 'white',
    padding: '30px',
    borderRadius: '8px',
    marginBottom: '30px',
    boxShadow: '0 2px 4px rgba(0,0,0,0.1)',
  },
  form: {
    display: 'flex',
    flexDirection: 'column',
    gap: '15px',
  },
  input: {
    padding: '12px',
    border: '1px solid #ddd',
    borderRadius: '4px',
    fontSize: '16px',
  },
  textarea: {
    padding: '12px',
    border: '1px solid #ddd',
    borderRadius: '4px',
    fontSize: '16px',
    fontFamily: 'inherit',
    resize: 'vertical',
  },
  createButton: {
    padding: '12px',
    backgroundColor: '#007bff',
    color: 'white',
    border: 'none',
    borderRadius: '4px',
    fontSize: '16px',
    cursor: 'pointer',
  },
  notesSection: {
    backgroundColor: 'white',
    padding: '30px',
    borderRadius: '8px',
    boxShadow: '0 2px 4px rgba(0,0,0,0.1)',
  },
  notesList: {
    display: 'grid',
    gap: '20px',
    marginTop: '20px',
  },
  noteCard: {
    padding: '20px',
    border: '1px solid #ddd',
    borderRadius: '8px',
    backgroundColor: '#fafafa',
  },
  noteTitle: {
    margin: '0 0 10px 0',
    color: '#333',
  },
  noteContent: {
    margin: '0 0 15px 0',
    color: '#666',
    whiteSpace: 'pre-wrap',
  },
  noteFooter: {
    display: 'flex',
    justifyContent: 'space-between',
    alignItems: 'center',
    paddingTop: '15px',
    borderTop: '1px solid #ddd',
  },
  noteDate: {
    fontSize: '14px',
    color: '#999',
  },
  deleteButton: {
    padding: '6px 12px',
    backgroundColor: '#dc3545',
    color: 'white',
    border: 'none',
    borderRadius: '4px',
    cursor: 'pointer',
    fontSize: '14px',
  },
  emptyState: {
    textAlign: 'center',
    color: '#999',
    padding: '40px',
  },
};

export default Notes;
EOF

echo "✓ Notes page created"

# Update App.jsx with routing
cat > client/src/App.jsx << 'EOF'
import React from 'react';
import { BrowserRouter as Router, Routes, Route, Navigate } from 'react-router-dom';
import { AuthProvider, useAuth } from './contexts/AuthContext';
import Login from './pages/Login';
import Notes from './pages/Notes';

function PrivateRoute({ children }) {
  const { user, loading } = useAuth();
  
  if (loading) {
    return <div>Loading...</div>;
  }
  
  return user ? children : <Navigate to="/" />;
}

function App() {
  return (
    <Router>
      <AuthProvider>
        <Routes>
          <Route path="/" element={<Login />} />
          <Route
            path="/notes"
            element={
              <PrivateRoute>
                <Notes />
              </PrivateRoute>
            }
          />
        </Routes>
      </AuthProvider>
    </Router>
  );
}

export default App;
EOF

echo "✓ App.jsx updated with routing"

echo ""
echo "================================"
echo "✓ Full application created!"
echo "================================"
echo ""
echo "Next steps:"
echo "1. Run: docker-compose up --build"
echo "2. Access: http://localhost:4000"
echo ""

