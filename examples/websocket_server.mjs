// WebSocket Server Example

const server = WebSocket.WebSocketServer(function(ws) {
  console.log('Client connected');
  
  ws.on('open', function() {
    console.log('WebSocket opened');
  });
  
  ws.on('message', function(message) {
    console.log('Received:', message);
    ws.send('Echo: ' + message);
  });
  
  ws.on('close', function() {
    console.log('Client disconnected');
  });
});

server.listen(8080, function() {
  console.log('WebSocket server on ws://localhost:8080');
});
