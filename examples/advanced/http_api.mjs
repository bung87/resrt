// HTTP API Server Example
// Demonstrates http server with JSON API

const server = http.createServer((req) => {
  console.log(`${req.method} ${req.url}`);
  
  // Health check
  if (req.url === '/health') {
    return {
      statusCode: 200,
      body: JSON.stringify({ status: 'ok', timestamp: Date.now() }),
      contentType: 'application/json'
    };
  }
  
  // Users API
  if (req.url === '/api/users') {
    const users = [
      { id: 1, name: 'Alice' },
      { id: 2, name: 'Bob' },
      { id: 3, name: 'Charlie' }
    ];
    return {
      statusCode: 200,
      body: JSON.stringify(users),
      contentType: 'application/json'
    };
  }
  
  // Echo endpoint
  if (req.url === '/api/echo') {
    return {
      statusCode: 200,
      body: JSON.stringify({ 
        method: req.method,
        url: req.url,
        body: req.body
      }),
      contentType: 'application/json'
    };
  }
  
  // 404 for unknown routes
  return {
    statusCode: 404,
    body: JSON.stringify({ error: 'Not found' }),
    contentType: 'application/json'
  };
});

const PORT = 3000;

server.listen(PORT, () => {
  console.log(`API Server running on http://localhost:${PORT}`);
  console.log('');
  console.log('Available endpoints:');
  console.log(`  GET http://localhost:${PORT}/health`);
  console.log(`  GET http://localhost:${PORT}/api/users`);
  console.log(`  POST http://localhost:${PORT}/api/echo`);
});
