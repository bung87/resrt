// TCP Server Example
const server = net.createServer((socket) => {
  console.log('Client connected');
  
  socket.on('data', (data) => {
    console.log('Received:', data);
    socket.write('Echo: ' + data);
  });
  
  socket.on('close', () => {
    console.log('Client disconnected');
  });
  
  socket.on('error', (err) => {
    console.log('Socket error:', err);
  });
});

server.listen(8124, () => {
  console.log('TCP Server listening on port 8124');
});
