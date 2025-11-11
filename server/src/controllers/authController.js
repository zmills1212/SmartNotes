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
