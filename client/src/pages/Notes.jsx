import React, { useState, useEffect } from 'react';
import { useAuth } from '../contexts/AuthContext';
import { notesAPI } from '../services/api';
import { useNavigate } from 'react-router-dom';

function Notes() {
  const [notes, setNotes] = useState([]);
  const [selectedNote, setSelectedNote] = useState(null);
  const [isCreatingNew, setIsCreatingNew] = useState(false);
  const [title, setTitle] = useState('');
  const [content, setContent] = useState('');
  const { user, logout } = useAuth();
  const navigate = useNavigate();

  useEffect(() => {
    loadNotes();
  }, []);

  const loadNotes = async () => {
    try {
      const response = await notesAPI.getAll();
      setNotes(response.data);
      if (response.data.length > 0 && !selectedNote) {
        selectNote(response.data[0]);
      }
    } catch (error) {
      console.error('Failed to load notes:', error);
    }
  };

  const selectNote = (note) => {
    setSelectedNote(note);
    setTitle(note.title);
    setContent(note.content);
    setIsCreatingNew(false);
  };

  const startNewNote = () => {
    setIsCreatingNew(true);
    setSelectedNote(null);
    setTitle('');
    setContent('');
  };

  const saveNote = async () => {
    try {
      if (isCreatingNew) {
        await notesAPI.create({
          title: title || 'Untitled',
          content: content,
          contentEncrypted: false,
          isSensitive: false,
        });
      } else if (selectedNote) {
        await notesAPI.update(selectedNote.id, {
          title: title || 'Untitled',
          content: content,
          contentEncrypted: false,
          isSensitive: false,
        });
      }
      setIsCreatingNew(false);
      loadNotes();
    } catch (error) {
      console.error('Failed to save note:', error);
    }
  };

  const deleteNote = async (id) => {
    if (!window.confirm('Delete this note?')) return;
    
    try {
      await notesAPI.delete(id);
      setSelectedNote(null);
      setTitle('');
      setContent('');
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
      {/* Left Sidebar */}
      <div style={styles.sidebar}>
        <div style={styles.sidebarHeader}>
          <h2 style={styles.sidebarTitle}>Notes</h2>
          <button onClick={startNewNote} style={styles.newNoteButton}>
            +
          </button>
        </div>
        
        <div style={styles.notesList}>
          {notes.map((note) => (
            <div
              key={note.id}
              onClick={() => selectNote(note)}
              style={{
                ...styles.noteItem,
                ...(selectedNote?.id === note.id ? styles.noteItemActive : {})
              }}
            >
              <div style={styles.noteItemTitle}>{note.title}</div>
              <div style={styles.noteItemPreview}>
                {note.content.substring(0, 50)}...
              </div>
              <div style={styles.noteItemDate}>
                {new Date(note.created_at).toLocaleDateString()}
              </div>
            </div>
          ))}
          
          {notes.length === 0 && (
            <div style={styles.emptyState}>
              No notes yet. Click + to create one!
            </div>
          )}
        </div>
        
        <div style={styles.sidebarFooter}>
          <span style={styles.userEmail}>{user?.email}</span>
          <button onClick={handleLogout} style={styles.logoutButton}>
            Logout
          </button>
        </div>
      </div>

      {/* Main Content Area */}
      <div style={styles.mainContent}>
        {(selectedNote || isCreatingNew) ? (
          <>
            <div style={styles.toolbar}>
              <input
                type="text"
                placeholder="Title"
                value={title}
                onChange={(e) => setTitle(e.target.value)}
                style={styles.titleInput}
              />
              <div style={styles.toolbarButtons}>
                <button onClick={saveNote} style={styles.saveButton}>
                  Save
                </button>
                {selectedNote && (
                  <button 
                    onClick={() => deleteNote(selectedNote.id)} 
                    style={styles.deleteButton}
                  >
                    Delete
                  </button>
                )}
              </div>
            </div>
            
            <textarea
              placeholder="Start writing..."
              value={content}
              onChange={(e) => setContent(e.target.value)}
              style={styles.contentArea}
            />
          </>
        ) : (
          <div style={styles.emptyMainContent}>
            <h2>Select a note or create a new one</h2>
          </div>
        )}
      </div>
    </div>
  );
}

const styles = {
  container: {
    display: 'flex',
    height: '100vh',
    backgroundColor: '#f5f5f5',
  },
  
  // Sidebar styles
  sidebar: {
    width: '280px',
    backgroundColor: '#2c2c2c',
    color: '#ffffff',
    display: 'flex',
    flexDirection: 'column',
    borderRight: '1px solid #1a1a1a',
  },
  sidebarHeader: {
    padding: '20px',
    display: 'flex',
    justifyContent: 'space-between',
    alignItems: 'center',
    borderBottom: '1px solid #3a3a3a',
  },
  sidebarTitle: {
    margin: 0,
    fontSize: '24px',
    fontWeight: '600',
  },
  newNoteButton: {
    width: '36px',
    height: '36px',
    borderRadius: '50%',
    border: 'none',
    backgroundColor: '#FFD60A',
    color: '#000',
    fontSize: '24px',
    cursor: 'pointer',
    display: 'flex',
    alignItems: 'center',
    justifyContent: 'center',
  },
  notesList: {
    flex: 1,
    overflowY: 'auto',
  },
  noteItem: {
    padding: '16px 20px',
    cursor: 'pointer',
    borderBottom: '1px solid #3a3a3a',
    transition: 'background-color 0.2s',
  },
  noteItemActive: {
    backgroundColor: '#3a3a3a',
  },
  noteItemTitle: {
    fontSize: '16px',
    fontWeight: '600',
    marginBottom: '6px',
    overflow: 'hidden',
    textOverflow: 'ellipsis',
    whiteSpace: 'nowrap',
  },
  noteItemPreview: {
    fontSize: '13px',
    color: '#999',
    marginBottom: '6px',
    overflow: 'hidden',
    textOverflow: 'ellipsis',
    whiteSpace: 'nowrap',
  },
  noteItemDate: {
    fontSize: '11px',
    color: '#666',
  },
  sidebarFooter: {
    padding: '16px 20px',
    borderTop: '1px solid #3a3a3a',
    display: 'flex',
    justifyContent: 'space-between',
    alignItems: 'center',
  },
  userEmail: {
    fontSize: '12px',
    color: '#999',
    overflow: 'hidden',
    textOverflow: 'ellipsis',
  },
  logoutButton: {
    padding: '6px 12px',
    backgroundColor: 'transparent',
    color: '#FF453A',
    border: '1px solid #FF453A',
    borderRadius: '4px',
    cursor: 'pointer',
    fontSize: '12px',
  },
  emptyState: {
    padding: '40px 20px',
    textAlign: 'center',
    color: '#666',
    fontSize: '14px',
  },
  
  // Main content styles
  mainContent: {
    flex: 1,
    display: 'flex',
    flexDirection: 'column',
    backgroundColor: '#ffffff',
  },
  toolbar: {
    padding: '20px 40px',
    borderBottom: '1px solid #e0e0e0',
    display: 'flex',
    justifyContent: 'space-between',
    alignItems: 'center',
  },
  titleInput: {
    flex: 1,
    border: 'none',
    fontSize: '28px',
    fontWeight: '600',
    outline: 'none',
    color: '#000',
  },
  toolbarButtons: {
    display: 'flex',
    gap: '10px',
  },
  saveButton: {
    padding: '10px 24px',
    backgroundColor: '#007AFF',
    color: 'white',
    border: 'none',
    borderRadius: '6px',
    cursor: 'pointer',
    fontSize: '14px',
    fontWeight: '500',
  },
  deleteButton: {
    padding: '10px 24px',
    backgroundColor: 'transparent',
    color: '#FF453A',
    border: '1px solid #FF453A',
    borderRadius: '6px',
    cursor: 'pointer',
    fontSize: '14px',
    fontWeight: '500',
  },
  contentArea: {
    flex: 1,
    padding: '40px',
    border: 'none',
    outline: 'none',
    fontSize: '16px',
    lineHeight: '1.6',
    fontFamily: 'inherit',
    resize: 'none',
  },
  emptyMainContent: {
    flex: 1,
    display: 'flex',
    alignItems: 'center',
    justifyContent: 'center',
    color: '#999',
  },
};

export default Notes;
