// HTTP Server Example for resrt
// Run with: resrt server.mjs

const server = http.createServer((req) => {
  console.log(`${req.method} ${req.url}`);
  
  // Route handling
  if (req.url === '/') {
    return {
      statusCode: 200,
      body: '<h1>Hello from resrt HTTP Server!</h1>',
      contentType: 'text/html'
    };
  }
  
  if (req.url === '/api/hello') {
    return {
      statusCode: 200,
      body: JSON.stringify({ message: 'Hello, World!' }),
      contentType: 'application/json'
    };
  }
  
  if (req.url === '/api/echo') {
    return {
      statusCode: 200,
      body: req.body || 'No body received',
      contentType: 'text/plain'
    };
  }
  
  // 404 for unknown routes
  return {
    statusCode: 404,
    body: 'Not Found',
    contentType: 'text/plain'
  };
});

const PORT = 3000;

server.listen(PORT, () => {
  console.log(`Server running at http://localhost:${PORT}/`);
});
