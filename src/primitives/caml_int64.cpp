#include "resrt/primitives.h"
#include <cstdint>

namespace resrt {
namespace primitives {

// Int64 representation:
// For platforms with BigInt support: use BigInt directly
// Otherwise: use object with high/low 32-bit parts

// Check if BigInt is available (JSC 10.12+)
static bool hasBigInt(JSContextRef ctx) {
    // Try to create a BigInt - if it fails, not supported
    JSObjectRef global = JSContextGetGlobalObject(ctx);
    JSStringRef bigintName = JSStringCreateWithUTF8CString("BigInt");
    bool has = JSObjectHasProperty(ctx, global, bigintName);
    JSStringRelease(bigintName);
    return has;
}

// Create Int64 value
static JSValueRef makeInt64(JSContextRef ctx, int64_t value) {
    if (hasBigInt(ctx)) {
        // Use BigInt
        JSObjectRef global = JSContextGetGlobalObject(ctx);
        JSStringRef bigintName = JSStringCreateWithUTF8CString("BigInt");
        JSValueRef bigintCtor = JSObjectGetProperty(ctx, global, bigintName, nullptr);
        JSObjectRef bigintFunc = JSValueToObject(ctx, bigintCtor, nullptr);
        JSStringRelease(bigintName);
        
        // Create from string representation
        std::string str = std::to_string(value);
        JSStringRef jsStr = JSStringCreateWithUTF8CString(str.c_str());
        JSValueRef arg = JSValueMakeString(ctx, jsStr);
        JSStringRelease(jsStr);
        
        JSValueRef exception = nullptr;
        JSValueRef result = JSObjectCallAsFunction(ctx, bigintFunc, nullptr, 1, &arg, &exception);
        return exception ? JSValueMakeNumber(ctx, static_cast<double>(value)) : result;
    } else {
        // Fallback: return as double (loses precision for large values)
        return JSValueMakeNumber(ctx, static_cast<double>(value));
    }
}

// Extract Int64 value
static int64_t getInt64(JSContextRef ctx, JSValueRef value) {
    // Try to get as number first
    if (JSValueIsNumber(ctx, value)) {
        return static_cast<int64_t>(JSValueToNumber(ctx, value, nullptr));
    }
    
    // Try string conversion
    JSStringRef str = JSValueToStringCopy(ctx, value, nullptr);
    size_t size = JSStringGetMaximumUTF8CStringSize(str);
    std::vector<char> buffer(size);
    JSStringGetUTF8CString(str, buffer.data(), size);
    JSStringRelease(str);
    
    return std::strtoll(buffer.data(), nullptr, 10);
}

// Int64 operations
Value caml_int64_add(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value(ctx, makeInt64(ctx, 0));
    }
    
    int64_t a = getInt64(ctx, args[0].jsValue());
    int64_t b = getInt64(ctx, args[1].jsValue());
    
    return Value(ctx, makeInt64(ctx, a + b));
}

Value caml_int64_sub(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value(ctx, makeInt64(ctx, 0));
    }
    
    int64_t a = getInt64(ctx, args[0].jsValue());
    int64_t b = getInt64(ctx, args[1].jsValue());
    
    return Value(ctx, makeInt64(ctx, a - b));
}

Value caml_int64_mul(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value(ctx, makeInt64(ctx, 0));
    }
    
    int64_t a = getInt64(ctx, args[0].jsValue());
    int64_t b = getInt64(ctx, args[1].jsValue());
    
    return Value(ctx, makeInt64(ctx, a * b));
}

Value caml_int64_div(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value(ctx, makeInt64(ctx, 0));
    }
    
    int64_t a = getInt64(ctx, args[0].jsValue());
    int64_t b = getInt64(ctx, args[1].jsValue());
    
    if (b == 0) {
        // Division by zero - should raise exception
        return Value(ctx, makeInt64(ctx, 0));
    }
    
    return Value(ctx, makeInt64(ctx, a / b));
}

Value caml_int64_mod(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value(ctx, makeInt64(ctx, 0));
    }
    
    int64_t a = getInt64(ctx, args[0].jsValue());
    int64_t b = getInt64(ctx, args[1].jsValue());
    
    if (b == 0) {
        return Value(ctx, makeInt64(ctx, 0));
    }
    
    return Value(ctx, makeInt64(ctx, a % b));
}

Value caml_int64_and(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value(ctx, makeInt64(ctx, 0));
    }
    
    int64_t a = getInt64(ctx, args[0].jsValue());
    int64_t b = getInt64(ctx, args[1].jsValue());
    
    return Value(ctx, makeInt64(ctx, a & b));
}

Value caml_int64_or(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value(ctx, makeInt64(ctx, 0));
    }
    
    int64_t a = getInt64(ctx, args[0].jsValue());
    int64_t b = getInt64(ctx, args[1].jsValue());
    
    return Value(ctx, makeInt64(ctx, a | b));
}

Value caml_int64_xor(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value(ctx, makeInt64(ctx, 0));
    }
    
    int64_t a = getInt64(ctx, args[0].jsValue());
    int64_t b = getInt64(ctx, args[1].jsValue());
    
    return Value(ctx, makeInt64(ctx, a ^ b));
}

Value caml_int64_shift_left(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value(ctx, makeInt64(ctx, 0));
    }
    
    int64_t a = getInt64(ctx, args[0].jsValue());
    int32_t b = args[1].toInt32();
    
    return Value(ctx, makeInt64(ctx, a << b));
}

Value caml_int64_shift_right(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value(ctx, makeInt64(ctx, 0));
    }
    
    int64_t a = getInt64(ctx, args[0].jsValue());
    int32_t b = args[1].toInt32();
    
    return Value(ctx, makeInt64(ctx, a >> b));
}

Value caml_int64_of_int(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        return Value(ctx, makeInt64(ctx, 0));
    }
    
    int64_t val = static_cast<int64_t>(args[0].toInt32());
    return Value(ctx, makeInt64(ctx, val));
}

Value caml_int64_to_int(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        return Value::fromInt32(ctx, 0);
    }
    
    int64_t val = getInt64(ctx, args[0].jsValue());
    return Value::fromInt32(ctx, static_cast<int32_t>(val));
}

Value caml_int64_of_float(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        return Value(ctx, makeInt64(ctx, 0));
    }
    
    int64_t val = static_cast<int64_t>(args[0].toNumber());
    return Value(ctx, makeInt64(ctx, val));
}

Value caml_int64_to_float(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        return Value::fromNumber(ctx, 0.0);
    }
    
    int64_t val = getInt64(ctx, args[0].jsValue());
    return Value::fromNumber(ctx, static_cast<double>(val));
}

Value caml_int64_of_string(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        return Value(ctx, makeInt64(ctx, 0));
    }
    
    std::string str = args[0].toString();
    int64_t val = std::strtoll(str.c_str(), nullptr, 10);
    return Value(ctx, makeInt64(ctx, val));
}

Value caml_int64_to_string(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        return Value::fromString(ctx, "0");
    }
    
    int64_t val = getInt64(ctx, args[0].jsValue());
    return Value::fromString(ctx, std::to_string(val));
}

} // namespace primitives
} // namespace resrt
