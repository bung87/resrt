#include "resrt/primitives.h"

namespace resrt {
namespace primitives {

// Raise an exception with given value
Value caml_raise(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        // Raise generic error
        JSObjectRef error = JSObjectMakeError(ctx, 0, nullptr, nullptr);
        JSValueRef exception = error;
        JSObjectCallAsFunction(ctx, nullptr, nullptr, 0, nullptr, &exception);
        return Value::undefined(ctx);
    }
    
    JSValueRef exception = args[0].jsValue();
    
    // In JSC, we need to throw via the exception pointer mechanism
    // Since we can't directly throw from a callback, we return an error object
    // that will be handled by the runtime
    JSObjectRef error = JSObjectMakeError(ctx, 1, &exception, nullptr);
    
    // Set the RE_EXN_ID property for ReScript compatibility
    if (JSValueIsObject(ctx, exception)) {
        JSObjectRef exc_obj = JSValueToObject(ctx, exception, nullptr);
        JSStringRef exnIdName = JSStringCreateWithUTF8CString("RE_EXN_ID");
        if (JSObjectHasProperty(ctx, exc_obj, exnIdName)) {
            JSValueRef exn_id = JSObjectGetProperty(ctx, exc_obj, exnIdName, nullptr);
            JSObjectSetProperty(ctx, error, exnIdName, exn_id, kJSPropertyAttributeNone, nullptr);
        }
        JSStringRelease(exnIdName);
    }
    
    return Value(ctx, error);
}

// Raise a constant exception
Value caml_raise_constant(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        return Value::undefined(ctx);
    }
    
    return caml_raise(ctx, this_obj, args);
}

// Raise exception with one argument
Value caml_raise_with_arg(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value::undefined(ctx);
    }
    
    // args[0] is the exception constructor/tag
    // args[1] is the argument
    JSObjectRef error = JSObjectMakeError(ctx, 0, nullptr, nullptr);
    
    // Set _0 property for the argument
    JSStringRef arg0Name = JSStringCreateWithUTF8CString("_0");
    JSObjectSetProperty(ctx, error, arg0Name, args[1].jsValue(), kJSPropertyAttributeNone, nullptr);
    JSStringRelease(arg0Name);
    
    // Copy RE_EXN_ID if present
    if (JSValueIsObject(ctx, args[0].jsValue())) {
        JSObjectRef exc_obj = JSValueToObject(ctx, args[0].jsValue(), nullptr);
        JSStringRef exnIdName = JSStringCreateWithUTF8CString("RE_EXN_ID");
        if (JSObjectHasProperty(ctx, exc_obj, exnIdName)) {
            JSValueRef exn_id = JSObjectGetProperty(ctx, exc_obj, exnIdName, nullptr);
            JSObjectSetProperty(ctx, error, exnIdName, exn_id, kJSPropertyAttributeNone, nullptr);
        }
        JSStringRelease(exnIdName);
    }
    
    return Value(ctx, error);
}

// Raise exception with string argument
Value caml_raise_with_string(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value::undefined(ctx);
    }
    
    JSStringRef msg = JSValueToStringCopy(ctx, args[1].jsValue(), nullptr);
    JSValueRef msg_val = JSValueMakeString(ctx, msg);
    JSObjectRef error = JSObjectMakeError(ctx, 1, &msg_val, nullptr);
    JSStringRelease(msg);
    
    // Copy RE_EXN_ID if present
    if (JSValueIsObject(ctx, args[0].jsValue())) {
        JSObjectRef exc_obj = JSValueToObject(ctx, args[0].jsValue(), nullptr);
        JSStringRef exnIdName = JSStringCreateWithUTF8CString("RE_EXN_ID");
        if (JSObjectHasProperty(ctx, exc_obj, exnIdName)) {
            JSValueRef exn_id = JSObjectGetProperty(ctx, exc_obj, exnIdName, nullptr);
            JSObjectSetProperty(ctx, error, exnIdName, exn_id, kJSPropertyAttributeNone, nullptr);
        }
        JSStringRelease(exnIdName);
    }
    
    return Value(ctx, error);
}

// Fail with message
Value caml_failwith(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        JSStringRef msg = JSStringCreateWithUTF8CString("Failure");
        JSValueRef msg_val = JSValueMakeString(ctx, msg);
        JSObjectRef error = JSObjectMakeError(ctx, 1, &msg_val, nullptr);
        JSStringRelease(msg);
        return Value(ctx, error);
    }
    
    JSStringRef prefix = JSStringCreateWithUTF8CString("Failure: ");
    JSStringRef msg = JSValueToStringCopy(ctx, args[0].jsValue(), nullptr);
    
    // Concatenate
    JSStringRef combined = JSStringCreateWithUTF8CString(
        (std::string("Failure: ") + Value(ctx, JSValueMakeString(ctx, msg)).toString()).c_str()
    );
    
    JSValueRef msg_val = JSValueMakeString(ctx, combined);
    JSObjectRef error = JSObjectMakeError(ctx, 1, &msg_val, nullptr);
    
    JSStringRelease(prefix);
    JSStringRelease(msg);
    JSStringRelease(combined);
    
    // Set RE_EXN_ID
    JSStringRef exnIdName = JSStringCreateWithUTF8CString("RE_EXN_ID");
    JSStringRef failureVal = JSStringCreateWithUTF8CString("Failure");
    JSObjectSetProperty(ctx, error, exnIdName, JSValueMakeString(ctx, failureVal),
                        kJSPropertyAttributeNone, nullptr);
    JSStringRelease(failureVal);
    JSStringRelease(exnIdName);
    
    return Value(ctx, error);
}

// Invalid argument error
Value caml_invalid_argument(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        JSStringRef msg = JSStringCreateWithUTF8CString("Invalid_argument");
        JSValueRef msg_val = JSValueMakeString(ctx, msg);
        JSObjectRef error = JSObjectMakeError(ctx, 1, &msg_val, nullptr);
        JSStringRelease(msg);
        return Value(ctx, error);
    }
    
    JSStringRef msg = JSValueToStringCopy(ctx, args[0].jsValue(), nullptr);
    std::string full_msg = "Invalid_argument: " + Value(ctx, JSValueMakeString(ctx, msg)).toString();
    JSStringRelease(msg);
    
    JSStringRef combined = JSStringCreateWithUTF8CString(full_msg.c_str());
    JSValueRef msg_val = JSValueMakeString(ctx, combined);
    JSObjectRef error = JSObjectMakeError(ctx, 1, &msg_val, nullptr);
    JSStringRelease(combined);
    
    // Set RE_EXN_ID
    JSStringRef exnIdName = JSStringCreateWithUTF8CString("RE_EXN_ID");
    JSStringRef invalidArgVal = JSStringCreateWithUTF8CString("Invalid_argument");
    JSObjectSetProperty(ctx, error, exnIdName, JSValueMakeString(ctx, invalidArgVal),
                        kJSPropertyAttributeNone, nullptr);
    JSStringRelease(invalidArgVal);
    JSStringRelease(exnIdName);
    
    return Value(ctx, error);
}

} // namespace primitives
} // namespace resrt
