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
    config.headers.Authorization = 'Bearer ' + token;
  }
  return config;
});

export const authAPI = {
  register: (data) => api.post('/auth/register', data),
  login: (data) => api.post('/auth/login', data),
};

export const notesAPI = {
  getAll: () => api.get('/notes'),
  getOne: (id) => api.get('/notes/' + id),
  create: (data) => api.post('/notes', data),
  update: (id, data) => api.put('/notes/' + id, data),
  delete: (id) => api.delete('/notes/' + id),
};

export default api;
