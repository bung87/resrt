#include "resrt/primitives.h"
#include <cmath>
#include <cstdlib>

namespace resrt {
namespace primitives {

// Parse float from string
Value caml_float_of_string(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        return Value::fromNumber(ctx, 0.0);
    }
    
    std::string str = args[0].toString();
    
    // Handle special cases
    if (str == "nan" || str == "NaN") {
        return Value::fromNumber(ctx, std::nan(""));
    }
    if (str == "inf" || str == "infinity" || str == "+inf") {
        return Value::fromNumber(ctx, std::numeric_limits<double>::infinity());
    }
    if (str == "-inf" || str == "-infinity") {
        return Value::fromNumber(ctx, -std::numeric_limits<double>::infinity());
    }
    
    double result = std::strtod(str.c_str(), nullptr);
    return Value::fromNumber(ctx, result);
}

// Float to int conversion
Value caml_int_of_float(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        return Value::fromInt32(ctx, 0);
    }
    
    double val = args[0].toNumber();
    
    // OCaml truncates toward zero
    int32_t result = static_cast<int32_t>(val);
    return Value::fromInt32(ctx, result);
}

// Int to float conversion
Value caml_float_of_int(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        return Value::fromNumber(ctx, 0.0);
    }
    
    int32_t val = args[0].toInt32();
    return Value::fromNumber(ctx, static_cast<double>(val));
}

// Classify float (FP_normal, FP_subnormal, FP_zero, FP_infinite, FP_nan)
Value caml_classify_float(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        return Value::fromInt32(ctx, 0); // FP_nan
    }
    
    double val = args[0].toNumber();
    
    // Return values matching OCaml's classification
    // 0: FP_nan, 1: FP_infinite, 2: FP_zero, 3: FP_subnormal, 4: FP_normal
    if (std::isnan(val)) {
        return Value::fromInt32(ctx, 0);
    }
    if (std::isinf(val)) {
        return Value::fromInt32(ctx, 1);
    }
    if (val == 0.0) {
        return Value::fromInt32(ctx, 2);
    }
    if (std::fabs(val) < std::numeric_limits<double>::min()) {
        return Value::fromInt32(ctx, 3);
    }
    return Value::fromInt32(ctx, 4);
}

// Modf - split into fractional and integer parts
Value caml_modf_float(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        // Return array [0.0, 0.0]
        JSObjectRef arr = JSObjectMakeArray(ctx, 0, nullptr, nullptr);
        JSObjectSetPropertyAtIndex(ctx, arr, 0, JSValueMakeNumber(ctx, 0.0), nullptr);
        JSObjectSetPropertyAtIndex(ctx, arr, 1, JSValueMakeNumber(ctx, 0.0), nullptr);
        return Value(ctx, arr);
    }
    
    double val = args[0].toNumber();
    
    double intpart;
    double fracpart = std::modf(val, &intpart);
    
    JSObjectRef arr = JSObjectMakeArray(ctx, 0, nullptr, nullptr);
    JSObjectSetPropertyAtIndex(ctx, arr, 0, JSValueMakeNumber(ctx, fracpart), nullptr);
    JSObjectSetPropertyAtIndex(ctx, arr, 1, JSValueMakeNumber(ctx, intpart), nullptr);
    
    // Set length
    JSStringRef lengthName = JSStringCreateWithUTF8CString("length");
    JSObjectSetProperty(ctx, arr, lengthName, JSValueMakeNumber(ctx, 2),
                        kJSPropertyAttributeNone, nullptr);
    JSStringRelease(lengthName);
    
    return Value(ctx, arr);
}

// Frexp - extract mantissa and exponent
Value caml_frexp_float(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.empty()) {
        JSObjectRef arr = JSObjectMakeArray(ctx, 0, nullptr, nullptr);
        JSObjectSetPropertyAtIndex(ctx, arr, 0, JSValueMakeNumber(ctx, 0.0), nullptr);
        JSObjectSetPropertyAtIndex(ctx, arr, 1, JSValueMakeNumber(ctx, 0.0), nullptr);
        return Value(ctx, arr);
    }
    
    double val = args[0].toNumber();
    
    int exp;
    double mantissa = std::frexp(val, &exp);
    
    JSObjectRef arr = JSObjectMakeArray(ctx, 0, nullptr, nullptr);
    JSObjectSetPropertyAtIndex(ctx, arr, 0, JSValueMakeNumber(ctx, mantissa), nullptr);
    JSObjectSetPropertyAtIndex(ctx, arr, 1, JSValueMakeNumber(ctx, exp), nullptr);
    
    // Set length
    JSStringRef lengthName = JSStringCreateWithUTF8CString("length");
    JSObjectSetProperty(ctx, arr, lengthName, JSValueMakeNumber(ctx, 2),
                        kJSPropertyAttributeNone, nullptr);
    JSStringRelease(lengthName);
    
    return Value(ctx, arr);
}

// Ldexp - load exponent
Value caml_ldexp_float(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args) {
    if (args.size() < 2) {
        return Value::fromNumber(ctx, 0.0);
    }
    
    double mantissa = args[0].toNumber();
    int exp = args[1].toInt32();
    
    double result = std::ldexp(mantissa, exp);
    return Value::fromNumber(ctx, result);
}

} // namespace primitives
} // namespace resrt
