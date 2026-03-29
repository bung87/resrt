#include "resrt/primitives.h"
#include <cstring>

namespace resrt {
namespace primitives {

// Concatenate two strings
Value caml_string_concat(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value::fromString(ctx, "");
    }
    
    JSStringRef str1 = JSValueToStringCopy(ctx, args[0].jsValue(), nullptr);
    JSStringRef str2 = JSValueToStringCopy(ctx, args[1].jsValue(), nullptr);
    
    size_t len1 = JSStringGetMaximumUTF8CStringSize(str1);
    size_t len2 = JSStringGetMaximumUTF8CStringSize(str2);
    
    std::vector<char> buf1(len1);
    std::vector<char> buf2(len2);
    
    JSStringGetUTF8CString(str1, buf1.data(), len1);
    JSStringGetUTF8CString(str2, buf2.data(), len2);
    
    std::string result = std::string(buf1.data()) + std::string(buf2.data());
    
    JSStringRelease(str1);
    JSStringRelease(str2);
    
    return Value::fromString(ctx, result);
}

// Compare two strings
Value caml_string_compare(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value::fromInt32(ctx, 0);
    }
    
    JSStringRef str1 = JSValueToStringCopy(ctx, args[0].jsValue(), nullptr);
    JSStringRef str2 = JSValueToStringCopy(ctx, args[1].jsValue(), nullptr);
    
    // Use JSStringIsEqual first for fast path
    if (JSStringIsEqual(str1, str2)) {
        JSStringRelease(str1);
        JSStringRelease(str2);
        return Value::fromInt32(ctx, 0);
    }
    
    // Convert to UTF8 for comparison
    size_t len1 = JSStringGetMaximumUTF8CStringSize(str1);
    size_t len2 = JSStringGetMaximumUTF8CStringSize(str2);
    
    std::vector<char> buf1(len1);
    std::vector<char> buf2(len2);
    
    JSStringGetUTF8CString(str1, buf1.data(), len1);
    JSStringGetUTF8CString(str2, buf2.data(), len2);
    
    int result = std::strcmp(buf1.data(), buf2.data());
    
    JSStringRelease(str1);
    JSStringRelease(str2);
    
    return Value::fromInt32(ctx, result < 0 ? -1 : (result > 0 ? 1 : 0));
}

// String equality
Value caml_string_equal(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value::fromBool(ctx, false);
    }
    
    JSStringRef str1 = JSValueToStringCopy(ctx, args[0].jsValue(), nullptr);
    JSStringRef str2 = JSValueToStringCopy(ctx, args[1].jsValue(), nullptr);
    
    bool result = JSStringIsEqual(str1, str2);
    
    JSStringRelease(str1);
    JSStringRelease(str2);
    
    return Value::fromBool(ctx, result);
}

// Get character at index
Value caml_string_get(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value::undefined(ctx);
    }
    
    JSStringRef str = JSValueToStringCopy(ctx, args[0].jsValue(), nullptr);
    int32_t index = args[1].toInt32();
    
    size_t len = JSStringGetLength(str);
    
    if (index < 0 || static_cast<size_t>(index) >= len) {
        JSStringRelease(str);
        // Should raise exception, but return undefined for now
        return Value::undefined(ctx);
    }
    
    // Get character at index
    // Note: JSString uses UTF-16, but for ASCII range we can use this
    const JSChar* chars = JSStringGetCharactersPtr(str);
    char ascii_char = static_cast<char>(chars[index] & 0xFF);
    
    std::string result(1, ascii_char);
    
    JSStringRelease(str);
    
    return Value::fromString(ctx, result);
}

// Extract substring
Value caml_string_sub(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 3) {
        return Value::fromString(ctx, "");
    }
    
    JSStringRef str = JSValueToStringCopy(ctx, args[0].jsValue(), nullptr);
    int32_t offset = args[1].toInt32();
    int32_t length = args[2].toInt32();
    
    size_t total_len = JSStringGetLength(str);
    
    if (offset < 0 || length < 0 || static_cast<size_t>(offset + length) > total_len) {
        JSStringRelease(str);
        return Value::fromString(ctx, "");
    }
    
    const JSChar* chars = JSStringGetCharactersPtr(str);
    
    // Convert to UTF8 substring
    // For simplicity, assume ASCII
    std::string result;
    result.reserve(length);
    for (int32_t i = 0; i < length; i++) {
        result.push_back(static_cast<char>(chars[offset + i] & 0xFF));
    }
    
    JSStringRelease(str);
    
    return Value::fromString(ctx, result);
}

} // namespace primitives
} // namespace resrt
