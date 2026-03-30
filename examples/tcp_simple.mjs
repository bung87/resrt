const server = net.createServer((socket) => {
  console.log('Client connected!');
  
  socket.on('data', (data) => {
    console.log('Got data:', data);
  });
});

server.listen(8125, () => {
  console.log('Server ready');
});
