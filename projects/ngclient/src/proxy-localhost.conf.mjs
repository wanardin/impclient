export default {
  '/api': {
    target: 'http://localhost:8201',
    secure: false,
  },
  '/notifications': {
    target: 'http://localhost:8201',
    secure: false,
    ws: true,
  },
};
