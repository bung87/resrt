#pragma once

#include "runtime.h"

namespace resrt {

/**
 * Registry for ReScript primitive implementations
 * 
 * ReScript compiler generates calls to Caml_* functions.
 * This registry installs those functions into the global scope.
 */
class PrimitiveRegistry {
public:
    explicit PrimitiveRegistry(Runtime* runtime);
    ~PrimitiveRegistry();

    /**
     * Install all primitive functions
     */
    void installAll();

private:
    // Object primitives (Caml_obj)
    void installObjPrimitives();
    
    // Array primitives (Caml_array)
    void installArrayPrimitives();
    
    // Currying primitives (Curry)
    void installCurryPrimitives();
    
    // Exception primitives (Caml_exceptions)
    void installExceptionPrimitives();
    
    // String primitives (Caml_string)
    void installStringPrimitives();
    
    // Int64 primitives (Caml_int64)
    void installInt64Primitives();
    
    // Float primitives (Caml_float)
    void installFloatPrimitives();
    
    // I/O primitives (Caml_io)
    void installIOPrimitives();
    
    // Belt primitives
    void installBeltPrimitives();
    
    // Helper to register a function
    void registerFunction(const std::string& module_name, 
                          const std::string& func_name,
                          std::function<Value(JSContextRef, JSObjectRef, const std::vector<Value>&)> callback);

    Runtime* runtime_;
};

/**
 * Individual primitive implementations
 * These are called from JavaScript
 */
namespace primitives {

// Caml_obj implementations
Value caml_obj_dup(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_obj_equal(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_obj_tag(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_obj_set_tag(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_obj_truncate(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_obj_make_forward(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);

// Caml_array implementations
Value caml_array_sub(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_array_concat(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_make_vect(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_array_blit(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_array_fill(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);

// Curry implementations
// These are optimized for different arities
Value curry_1(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value curry_2(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value curry_3(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value curry_4(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value curry_5(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value curry_6(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value curry_7(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value curry_8(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);

// Exception implementations
Value caml_raise(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_raise_constant(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_raise_with_arg(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_raise_with_string(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_failwith(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_invalid_argument(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);

// String implementations
Value caml_string_concat(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_string_compare(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_string_equal(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_string_get(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_string_sub(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);

// Int64 implementations (using BigInt or custom object)
Value caml_int64_add(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_int64_sub(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_int64_mul(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_int64_div(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_int64_mod(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_int64_and(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_int64_or(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_int64_xor(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_int64_shift_left(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_int64_shift_right(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_int64_of_int(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_int64_to_int(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_int64_of_float(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_int64_to_float(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_int64_of_string(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_int64_to_string(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);

// Float implementations
Value caml_float_of_string(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_int_of_float(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_float_of_int(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_classify_float(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_modf_float(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_frexp_float(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_ldexp_float(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);

// I/O implementations
Value caml_ml_open_descriptor_in(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_ml_open_descriptor_out(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_ml_input(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_ml_output(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_ml_output_char(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_ml_flush(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value caml_ml_close_channel(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);

// Belt.Array implementations
Value belt_array_map(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);
Value belt_array_reduce(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);

// Belt.Int implementations
Value belt_int_to_string(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);

// Belt.Float implementations
Value belt_float_to_string(JSContextRef ctx, JSObjectRef this_obj, const std::vector<Value>& args);

} // namespace primitives

} // namespace resrt
