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
