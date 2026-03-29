#include "resrt/primitives.h"

namespace resrt {

PrimitiveRegistry::PrimitiveRegistry(Runtime* runtime) 
    : runtime_(runtime) {
}

PrimitiveRegistry::~PrimitiveRegistry() = default;

void PrimitiveRegistry::installAll() {
    installObjPrimitives();
    installArrayPrimitives();
    installCurryPrimitives();
    installExceptionPrimitives();
    installStringPrimitives();
    installInt64Primitives();
    installFloatPrimitives();
    installIOPrimitives();
    installBeltPrimitives();
}

void PrimitiveRegistry::registerFunction(const std::string& module_name,
                                          const std::string& func_name,
                                          std::function<Value(JSContextRef, JSObjectRef, const std::vector<Value>&)> callback) {
    Object global = runtime_->global();
    
    // Get or create module object
    Value module_val;
    if (global.has(module_name)) {
        module_val = global.get(module_name);
    } else {
        module_val = Object::create(runtime_->context());
        global.set(module_name, module_val);
    }
    
    // Register function in module
    Object module_obj = module_val.toObject();
    Function func = Function::create(runtime_->context(), func_name, callback);
    module_obj.set(func_name, func);
}

void PrimitiveRegistry::installObjPrimitives() {
    registerFunction("Caml_obj", "caml_obj_dup", primitives::caml_obj_dup);
    registerFunction("Caml_obj", "caml_obj_equal", primitives::caml_obj_equal);
    registerFunction("Caml_obj", "caml_obj_tag", primitives::caml_obj_tag);
    registerFunction("Caml_obj", "caml_obj_set_tag", primitives::caml_obj_set_tag);
    registerFunction("Caml_obj", "caml_obj_truncate", primitives::caml_obj_truncate);
    registerFunction("Caml_obj", "caml_obj_make_forward", primitives::caml_obj_make_forward);
}

void PrimitiveRegistry::installArrayPrimitives() {
    registerFunction("Caml_array", "caml_array_sub", primitives::caml_array_sub);
    registerFunction("Caml_array", "caml_array_concat", primitives::caml_array_concat);
    registerFunction("Caml_array", "caml_make_vect", primitives::caml_make_vect);
    registerFunction("Caml_array", "caml_array_blit", primitives::caml_array_blit);
    registerFunction("Caml_array", "caml_array_fill", primitives::caml_array_fill);
}

void PrimitiveRegistry::installCurryPrimitives() {
    registerFunction("Curry", "_1", primitives::curry_1);
    registerFunction("Curry", "_2", primitives::curry_2);
    registerFunction("Curry", "_3", primitives::curry_3);
    registerFunction("Curry", "_4", primitives::curry_4);
    registerFunction("Curry", "_5", primitives::curry_5);
    registerFunction("Curry", "_6", primitives::curry_6);
    registerFunction("Curry", "_7", primitives::curry_7);
    registerFunction("Curry", "_8", primitives::curry_8);
}

void PrimitiveRegistry::installExceptionPrimitives() {
    registerFunction("Caml_exceptions", "caml_raise", primitives::caml_raise);
    registerFunction("Caml_exceptions", "caml_raise_constant", primitives::caml_raise_constant);
    registerFunction("Caml_exceptions", "caml_raise_with_arg", primitives::caml_raise_with_arg);
    registerFunction("Caml_exceptions", "caml_raise_with_string", primitives::caml_raise_with_string);
    registerFunction("Caml_exceptions", "caml_failwith", primitives::caml_failwith);
    registerFunction("Caml_exceptions", "caml_invalid_argument", primitives::caml_invalid_argument);
}

void PrimitiveRegistry::installStringPrimitives() {
    registerFunction("Caml_string", "caml_string_concat", primitives::caml_string_concat);
    registerFunction("Caml_string", "caml_string_compare", primitives::caml_string_compare);
    registerFunction("Caml_string", "caml_string_equal", primitives::caml_string_equal);
    registerFunction("Caml_string", "caml_string_get", primitives::caml_string_get);
    registerFunction("Caml_string", "caml_string_sub", primitives::caml_string_sub);
}

void PrimitiveRegistry::installInt64Primitives() {
    // TODO: Implement Int64 primitives
}

void PrimitiveRegistry::installFloatPrimitives() {
    registerFunction("Caml_float", "caml_float_of_string", primitives::caml_float_of_string);
    registerFunction("Caml_float", "caml_int_of_float", primitives::caml_int_of_float);
    registerFunction("Caml_float", "caml_float_of_int", primitives::caml_float_of_int);
    registerFunction("Caml_float", "caml_classify_float", primitives::caml_classify_float);
}

void PrimitiveRegistry::installIOPrimitives() {
    registerFunction("Caml_io", "caml_ml_output", primitives::caml_ml_output);
    registerFunction("Caml_io", "caml_ml_output_char", primitives::caml_ml_output_char);
    registerFunction("Caml_io", "caml_ml_flush", primitives::caml_ml_flush);
}

void PrimitiveRegistry::installBeltPrimitives() {
    // Belt.Array
    registerFunction("Belt_Array", "map", primitives::belt_array_map);
    registerFunction("Belt_Array", "reduce", primitives::belt_array_reduce);
    
    // Belt.Int
    registerFunction("Belt_Int", "toString", primitives::belt_int_to_string);
    
    // Belt.Float
    registerFunction("Belt_Float", "toString", primitives::belt_float_to_string);
}

} // namespace resrt
