#include "resrt/primitives.h"
#include <iostream>
#include <cstdio>

namespace resrt {
namespace primitives {

// I/O channel management
static std::FILE* getChannel(int fd) {
    switch (fd) {
        case 0: return stdin;
        case 1: return stdout;
        case 2: return stderr;
        default: return nullptr;
    }
}

// Open input channel (simplified - just returns fd)
Value caml_ml_open_descriptor_in(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        return Value::fromInt32(ctx, -1);
    }
    return args[0]; // Return fd as-is
}

// Open output channel
Value caml_ml_open_descriptor_out(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        return Value::fromInt32(ctx, -1);
    }
    return args[0]; // Return fd as-is
}

// Input from channel (simplified)
Value caml_ml_input(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    // Simplified implementation - real one would handle buffers
    return Value::fromInt32(ctx, 0);
}

// Output to channel
Value caml_ml_output(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 4) {
        return Value::undefined(ctx);
    }
    
    int fd = args[0].toInt32();
    std::string buffer = args[1].toString();
    int offset = args[2].toInt32();
    int length = args[3].toInt32();
    
    std::FILE* file = getChannel(fd);
    if (!file) {
        return Value::undefined(ctx);
    }
    
    // Write substring
    if (offset >= 0 && offset + length <= static_cast<int>(buffer.size())) {
        std::fwrite(buffer.data() + offset, 1, length, file);
    }
    
    return Value::undefined(ctx);
}

// Output single character
Value caml_ml_output_char(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value::undefined(ctx);
    }
    
    int fd = args[0].toInt32();
    int c = args[1].toInt32();
    
    std::FILE* file = getChannel(fd);
    if (!file) {
        return Value::undefined(ctx);
    }
    
    std::fputc(c, file);
    
    return Value::undefined(ctx);
}

// Flush output channel
Value caml_ml_flush(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        std::fflush(stdout);
        return Value::undefined(ctx);
    }
    
    int fd = args[0].toInt32();
    std::FILE* file = getChannel(fd);
    if (file) {
        std::fflush(file);
    }
    
    return Value::undefined(ctx);
}

// Close channel (no-op for stdio)
Value caml_ml_close_channel(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    // Don't actually close stdin/stdout/stderr
    return Value::undefined(ctx);
}

} // namespace primitives
} // namespace resrt
