/* QuickJS Wrapper for Nim
 * Simplifies the interface by handling JSValue marshaling
 */

#include "quickjs.h"
#include <string.h>

/* Context and Runtime creation - pass through */
JSRuntime* qjs_new_runtime(void) {
    return JS_NewRuntime();
}

void qjs_free_runtime(JSRuntime* rt) {
    JS_FreeRuntime(rt);
}

JSContext* qjs_new_context(JSRuntime* rt) {
    return JS_NewContext(rt);
}

void qjs_free_context(JSContext* ctx) {
    JS_FreeContext(ctx);
}

/* Get global object - return as opaque handle */
JSValue qjs_get_global_object(JSContext* ctx) {
    return JS_GetGlobalObject(ctx);
}

/* Create values */
JSValue qjs_new_object(JSContext* ctx) {
    return JS_NewObject(ctx);
}

JSValue qjs_new_array(JSContext* ctx) {
    return JS_NewArray(ctx);
}

JSValue qjs_new_int32(JSContext* ctx, int32_t val) {
    return JS_NewInt32(ctx, val);
}

JSValue qjs_new_float64(JSContext* ctx, double val) {
    return JS_NewFloat64(ctx, val);
}

JSValue qjs_new_string(JSContext* ctx, const char* str) {
    return JS_NewString(ctx, str);
}

JSValue qjs_new_cfunction(JSContext* ctx, JSCFunction* fn, const char* name, int length) {
    return JS_NewCFunction(ctx, fn, name, length);
}

/* Value operations */
JSValue qjs_dup_value(JSContext* ctx, JSValue v) {
    return JS_DupValue(ctx, v);
}

void qjs_free_value(JSContext* ctx, JSValue v) {
    JS_FreeValue(ctx, v);
}

/* Property access */
JSValue qjs_get_property_str(JSContext* ctx, JSValue obj, const char* prop) {
    return JS_GetPropertyStr(ctx, obj, prop);
}

int qjs_set_property_str(JSContext* ctx, JSValue obj, const char* prop, JSValue val) {
    return JS_SetPropertyStr(ctx, obj, prop, val);
}

JSValue qjs_get_property_uint32(JSContext* ctx, JSValue obj, uint32_t idx) {
    return JS_GetPropertyUint32(ctx, obj, idx);
}

int qjs_set_property_uint32(JSContext* ctx, JSValue obj, uint32_t idx, JSValue val) {
    return JS_SetPropertyUint32(ctx, obj, idx, val);
}

/* Function calling */
JSValue qjs_call(JSContext* ctx, JSValue fn, JSValue this_obj, int argc, JSValue* argv) {
    return JS_Call(ctx, fn, this_obj, argc, argv);
}

/* Type checking */
int qjs_is_undefined(JSValue v) {
    return JS_IsUndefined(v);
}

int qjs_is_null(JSValue v) {
    return JS_IsNull(v);
}

int qjs_is_bool(JSValue v) {
    return JS_IsBool(v);
}

int qjs_is_number(JSValue v) {
    return JS_IsNumber(v);
}

int qjs_is_string(JSContext* ctx, JSValue v) {
    return JS_IsString(v);
}

int qjs_is_object(JSValue v) {
    return JS_IsObject(v);
}

int qjs_is_array(JSContext* ctx, JSValue v) {
    return JS_IsArray(ctx, v);
}

int qjs_is_exception(JSValue v) {
    return JS_IsException(v);
}

/* Strict equality is complex - skip for now */

/* Type conversion */
int qjs_to_int32(JSContext* ctx, int32_t* pres, JSValue val) {
    return JS_ToInt32(ctx, pres, val);
}

int qjs_to_float64(JSContext* ctx, double* pres, JSValue val) {
    return JS_ToFloat64(ctx, pres, val);
}

int qjs_to_bool(JSContext* ctx, JSValue val) {
    return JS_ToBool(ctx, val);
}

const char* qjs_to_cstring(JSContext* ctx, JSValue val) {
    return JS_ToCString(ctx, val);
}

const char* qjs_to_cstring_len(JSContext* ctx, size_t* plen, JSValue val) {
    return JS_ToCStringLen(ctx, plen, val);
}

void qjs_free_cstring(JSContext* ctx, const char* p) {
    JS_FreeCString(ctx, p);
}

/* Exceptions */
JSValue qjs_get_exception(JSContext* ctx) {
    return JS_GetException(ctx);
}

/* Evaluation */
JSValue qjs_eval(JSContext* ctx, const char* input, size_t len, const char* filename, int flags) {
    return JS_Eval(ctx, input, len, filename, flags);
}

/* Special values */
JSValue qjs_get_undefined(void) {
    return JS_UNDEFINED;
}

JSValue qjs_get_null(void) {
    return JS_NULL;
}

JSValue qjs_get_true(void) {
    return JS_TRUE;
}

JSValue qjs_get_false(void) {
    return JS_FALSE;
}

/* Console output callbacks */
#include <stdio.h>

static JSValue js_console_log(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    for (int i = 0; i < argc; i++) {
        if (i > 0) printf(" ");
        const char* str = JS_ToCString(ctx, argv[i]);
        if (str) {
            printf("%s", str);
            JS_FreeCString(ctx, str);
        }
    }
    printf("\n");
    return JS_UNDEFINED;
}

static JSValue js_console_error(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    for (int i = 0; i < argc; i++) {
        if (i > 0) fprintf(stderr, " ");
        const char* str = JS_ToCString(ctx, argv[i]);
        if (str) {
            fprintf(stderr, "%s", str);
            JS_FreeCString(ctx, str);
        }
    }
    fprintf(stderr, "\n");
    return JS_UNDEFINED;
}

void qjs_setup_console(JSContext* ctx) {
    JSValue global = JS_GetGlobalObject(ctx);
    JSValue console = JS_NewObject(ctx);
    
    JSValue log_fn = JS_NewCFunction(ctx, js_console_log, "log", 1);
    JS_SetPropertyStr(ctx, console, "log", log_fn);
    
    JSValue error_fn = JS_NewCFunction(ctx, js_console_error, "error", 1);
    JS_SetPropertyStr(ctx, console, "error", error_fn);
    
    JS_SetPropertyStr(ctx, global, "console", console);
    JS_FreeValue(ctx, global);
}

/* Module loading support */
#include <stdlib.h>
#include <string.h>

/* Read file contents */
static char* read_file(const char* filename, size_t* out_len) {
    FILE* f = fopen(filename, "rb");
    if (!f) return NULL;
    
    fseek(f, 0, SEEK_END);
    long len = ftell(f);
    fseek(f, 0, SEEK_SET);
    
    char* buf = malloc(len + 1);
    if (!buf) {
        fclose(f);
        return NULL;
    }
    
    fread(buf, 1, len, f);
    buf[len] = '\0';
    fclose(f);
    
    if (out_len) *out_len = len;
    return buf;
}

/* Global variable to store base directory for module resolution */
static char* g_base_dir = NULL;
/* Current module being loaded - for relative path resolution */
static char* g_current_dir = NULL;

void qjs_set_base_dir(const char* dir) {
    if (g_base_dir) free(g_base_dir);
    g_base_dir = strdup(dir);
    if (g_current_dir) free(g_current_dir);
    g_current_dir = strdup(dir);
}

/* Get directory from a file path */
static char* get_dirname(const char* path) {
    char* copy = strdup(path);
    char* last_slash = strrchr(copy, '/');
    if (last_slash) {
        *last_slash = '\0';
        return copy;
    }
    free(copy);
    return strdup(".");
}

/* Resolve module path - looks in node_modules and handles relative paths */
static char* resolve_module_path(const char* name, const char* from_dir) {
    const char* base = from_dir ? from_dir : g_base_dir;
    if (!base) return NULL;
    
    /* Handle relative paths */
    if (name[0] == '.' && (name[1] == '/' || (name[1] == '.' && name[2] == '/'))) {
        size_t len = strlen(base) + strlen(name) + 2;
        char* path = malloc(len);
        snprintf(path, len, "%s/%s", base, name);
        return path;
    }
    
    /* Look in node_modules */
    size_t len = strlen(g_base_dir) + strlen("/node_modules/") + strlen(name) + 1;
    char* path = malloc(len);
    snprintf(path, len, "%s/node_modules/%s", g_base_dir, name);
    
    FILE* f = fopen(path, "r");
    if (f) {
        fclose(f);
        return path;
    }
    
    /* Try parent directories */
    char* parent = strdup(g_base_dir);
    for (int i = 0; i < 5; i++) {
        char* last_slash = strrchr(parent, '/');
        if (!last_slash) break;
        *last_slash = '\0';
        
        free(path);
        len = strlen(parent) + strlen("/node_modules/") + strlen(name) + 1;
        path = malloc(len);
        snprintf(path, len, "%s/node_modules/%s", parent, name);
        
        f = fopen(path, "r");
        if (f) {
            fclose(f);
            free(parent);
            return path;
        }
    }
    
    free(parent);
    free(path);
    return NULL;
}

/* Note: Module caching is done on the JS side in __moduleCache */
/* We don't cache in C to avoid memory management issues with runtime shutdown */

/* JS function: __loadModule(name, module, exports) */
static JSValue js_load_module(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    if (argc < 1) {
        return JS_ThrowTypeError(ctx, "Module name required");
    }
    
    const char* module_name = JS_ToCString(ctx, argv[0]);
    if (!module_name) {
        return JS_ThrowTypeError(ctx, "Invalid module name");
    }
    
    /* Resolve path using current directory context */
    char* path = resolve_module_path(module_name, g_current_dir);
    if (!path) {
        JS_FreeCString(ctx, module_name);
        return JS_ThrowReferenceError(ctx, "Module not found: %s", module_name);
    }
    JS_FreeCString(ctx, module_name);
    
    /* Read file */
    size_t code_len;
    char* code = read_file(path, &code_len);
    if (!code) {
        free(path);
        return JS_ThrowReferenceError(ctx, "Cannot read module: %s", path);
    }
    
    /* Save current directory and set new context */
    char* saved_dir = g_current_dir;
    g_current_dir = get_dirname(path);
    
    /* Create module wrapper */
    size_t wrapper_len = code_len + 100;
    char* wrapper = malloc(wrapper_len);
    snprintf(wrapper, wrapper_len, "(function(module, exports) {\n%s\n})(module, exports);", code);
    
    /* Execute */
    JSValue result = JS_Eval(ctx, wrapper, strlen(wrapper), path, 0);
    
    free(code);
    free(wrapper);
    
    /* Restore directory context */
    free(g_current_dir);
    g_current_dir = saved_dir;
    
    if (JS_IsException(result)) {
        free(path);
        return result;  /* Propagate exception */
    }
    
    JS_FreeValue(ctx, result);
    
    /* Get module.exports */
    JSValue global = JS_GetGlobalObject(ctx);
    JSValue module = JS_GetPropertyStr(ctx, global, "module");
    JSValue exports = JS_GetPropertyStr(ctx, module, "exports");
    
    JS_FreeValue(ctx, module);
    JS_FreeValue(ctx, global);
    
    free(path);
    
    return exports;
}

void qjs_setup_module_loader(JSContext* ctx) {
    JSValue global = JS_GetGlobalObject(ctx);
    JSValue load_fn = JS_NewCFunction(ctx, js_load_module, "__loadModule", 3);
    JS_SetPropertyStr(ctx, global, "__loadModule", load_fn);
    JS_FreeValue(ctx, global);
}
