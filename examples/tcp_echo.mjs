const server = net.createServer((socket) => {
  console.log('Client connected!');
  
  socket.on('data', (data) => {
    console.log('Received:', data.trim());
    socket.write('Echo: ' + data);
  });
  
  socket.on('close', () => {
    console.log('Client disconnected');
  });
});

server.listen(8128, () => {
  console.log('Echo server on port 8128');
});
