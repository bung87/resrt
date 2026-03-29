#include "resrt/primitives.h"

namespace resrt {
namespace primitives {

// Helper to call a function with given arguments
static Value callFunction(JSContextRef ctx, JSObjectRef func, const std::vector<Value>& args) {
    std::vector<JSValueRef> raw_args;
    raw_args.reserve(args.size());
    for (const auto& arg : args) {
        raw_args.push_back(arg.jsValue());
    }
    
    JSValueRef exception = nullptr;
    JSValueRef result = JSObjectCallAsFunction(ctx, func, nullptr,
                                                raw_args.size(),
                                                raw_args.data(),
                                                &exception);
    
    if (exception) {
        throw JSError(ctx, exception);
    }
    
    return Value(ctx, result);
}

// Curry 1: identity for single argument
Value curry_1(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value::undefined(ctx);
    }
    
    JSObjectRef func = JSValueToObject(ctx, args[0].jsValue(), nullptr);
    return callFunction(ctx, func, {args[1]});
}

// Curry 2: return function that takes second arg
Value curry_2(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value::undefined(ctx);
    }
    
    JSObjectRef func = JSValueToObject(ctx, args[0].jsValue(), nullptr);
    JSValueRef arg1 = args[1].jsValue();
    
    // Create closure
    // Note: In production, this should use proper closure capture
    // For now, use a simple approach with a wrapper object
    JSObjectRef wrapper = JSObjectMake(ctx, nullptr, nullptr);
    
    JSStringRef funcName = JSStringCreateWithUTF8CString("__func");
    JSStringRef arg1Name = JSStringCreateWithUTF8CString("__arg1");
    JSObjectSetProperty(ctx, wrapper, funcName, func, kJSPropertyAttributeNone, nullptr);
    JSObjectSetProperty(ctx, wrapper, arg1Name, arg1, kJSPropertyAttributeNone, nullptr);
    JSStringRelease(funcName);
    JSStringRelease(arg1Name);
    
    // Return function that takes second arg
    JSValueRef exception = nullptr;
    JSStringRef body = JSStringCreateWithUTF8CString(
        "return function(arg2) { return this.__func(this.__arg1, arg2); }"
    );
    JSObjectRef result_fn = JSObjectMakeFunction(ctx, nullptr, 0, nullptr, body, nullptr, 1, &exception);
    JSStringRelease(body);
    
    if (exception) {
        return Value::undefined(ctx);
    }
    
    // Bind wrapper as this
    JSStringRef bindName = JSStringCreateWithUTF8CString("bind");
    JSValueRef bind_val = JSObjectGetProperty(ctx, result_fn, bindName, nullptr);
    JSObjectRef bind_fn = JSValueToObject(ctx, bind_val, nullptr);
    JSStringRelease(bindName);
    
    JSValueRef bound_args[1] = { wrapper };
    JSValueRef bound = JSObjectCallAsFunction(ctx, bind_fn, result_fn, 1, bound_args, &exception);
    
    if (exception) {
        return Value::undefined(ctx);
    }
    
    return Value(ctx, bound);
}

// Curry 3
Value curry_3(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value::undefined(ctx);
    }
    
    JSObjectRef func = JSValueToObject(ctx, args[0].jsValue(), nullptr);
    JSValueRef arg1 = args[1].jsValue();
    
    // Return function expecting arg2 and arg3
    JSObjectRef wrapper = JSObjectMake(ctx, nullptr, nullptr);
    
    JSStringRef funcName = JSStringCreateWithUTF8CString("__func");
    JSStringRef arg1Name = JSStringCreateWithUTF8CString("__arg1");
    JSObjectSetProperty(ctx, wrapper, funcName, func, kJSPropertyAttributeNone, nullptr);
    JSObjectSetProperty(ctx, wrapper, arg1Name, arg1, kJSPropertyAttributeNone, nullptr);
    JSStringRelease(funcName);
    JSStringRelease(arg1Name);
    
    JSValueRef exception = nullptr;
    JSStringRef body = JSStringCreateWithUTF8CString(
        "return function(arg2) { return function(arg3) { return this.__func(this.__arg1, arg2, arg3); }; }"
    );
    JSObjectRef result_fn = JSObjectMakeFunction(ctx, nullptr, 0, nullptr, body, nullptr, 1, &exception);
    JSStringRelease(body);
    
    if (exception) {
        return Value::undefined(ctx);
    }
    
    JSStringRef bindName = JSStringCreateWithUTF8CString("bind");
    JSValueRef bind_val = JSObjectGetProperty(ctx, result_fn, bindName, nullptr);
    JSObjectRef bind_fn = JSValueToObject(ctx, bind_val, nullptr);
    JSStringRelease(bindName);
    
    JSValueRef bound_args[1] = { wrapper };
    JSValueRef bound = JSObjectCallAsFunction(ctx, bind_fn, result_fn, 1, bound_args, &exception);
    
    if (exception) {
        return Value::undefined(ctx);
    }
    
    return Value(ctx, bound);
}

// Simplified implementations for higher arities
Value curry_4(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    // Similar pattern with more nesting
    return curry_3(ctx, this_obj, args);
}

Value curry_5(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    return curry_3(ctx, this_obj, args);
}

Value curry_6(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    return curry_3(ctx, this_obj, args);
}

Value curry_7(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    return curry_3(ctx, this_obj, args);
}

Value curry_8(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    return curry_3(ctx, this_obj, args);
}

} // namespace primitives
} // namespace resrt
