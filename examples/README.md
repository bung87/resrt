# resrt Examples

This directory contains example programs demonstrating resrt's capabilities.

## Basic Examples

### process.mjs
Process API demonstration showing environment variables, arguments, and process info.

```bash
./resrt examples/process.mjs
```

### child_process.mjs
Executing shell commands with `execSync`.

```bash
./resrt examples/child_process.mjs
```

## HTTP Examples

### server.mjs
Simple HTTP server with routing.

```bash
./resrt examples/server.mjs
# In another terminal:
curl http://localhost:3000/hello
```

### http_api.mjs
REST API server with JSON responses.

```bash
./resrt examples/advanced/http_api.mjs
# Test endpoints:
curl http://localhost:3000/health
curl http://localhost:3000/api/users
```

## Network Examples

### tcp_echo.mjs
TCP echo server using `net.createServer()`.

```bash
./resrt examples/tcp_echo.mjs
# In another terminal:
echo "Hello" | nc localhost 8128
```

### websocket_server.mjs
WebSocket server (basic implementation).

```bash
./resrt examples/websocket_server.mjs
```

## File System Examples

### file_operations.mjs
File read/write, directory operations.

```bash
./resrt examples/advanced/file_operations.mjs
```

## Module Loading

### require_demo.mjs
Using `require()` for CommonJS modules.

```bash
./resrt examples/require_demo.mjs
```

## Running Examples

Most examples can be run directly:

```bash
./resrt examples/<example>.mjs
```

For HTTP/TCP/WebSocket servers, the server will keep running until you press Ctrl+C.
