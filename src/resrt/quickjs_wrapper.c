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

/* Forward declarations */
static JSValue js_load_module(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv);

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

/* Normalize a path by removing ./ and ../ components */
static char* normalize_path(const char* path) {
    char* result = malloc(strlen(path) + 1);
    char* out = result;
    const char* in = path;
    
    while (*in) {
        /* Skip ./ */
        if (in[0] == '.' && in[1] == '/') {
            in += 2;
            continue;
        }
        /* Handle ../ */
        if (in[0] == '.' && in[1] == '.' && in[2] == '/') {
            /* Go back one directory in output */
            if (out > result) {
                out--;  /* Skip trailing slash */
                while (out > result && *(out-1) != '/') out--;
            }
            in += 3;
            continue;
        }
        *out++ = *in++;
    }
    *out = '\0';
    
    /* Remove trailing slash */
    if (out > result && *(out-1) == '/') {
        *(out-1) = '\0';
    }
    
    return result;
}

/* Resolve module path - looks in node_modules and handles relative paths */
static char* resolve_module_path(const char* name, const char* from_dir) {
    const char* base = from_dir ? from_dir : g_base_dir;
    if (!base) return NULL;
    
    /* If it's already an absolute path, use it directly */
    if (name[0] == '/') {
        /* Verify the file exists */
        FILE* f = fopen(name, "r");
        if (f) {
            fclose(f);
            return strdup(name);
        }
        return NULL;
    }
    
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

/* ==================== ES Module Support ==================== */

/* Check if file should be treated as ES module */
static int is_es_module(const char* path) {
    /* Check for .mjs extension */
    size_t len = strlen(path);
    if (len > 4 && strcmp(path + len - 4, ".mjs") == 0) {
        return 1;
    }
    /* Check for .js files that might be ES modules */
    if (len > 3 && strcmp(path + len - 3, ".js") == 0) {
        /* Could check for "type": "module" in package.json here */
        /* For now, assume CommonJS for .js files */
        return 0;
    }
    return 0;
}

/* Native ES module loader for QuickJS */
static JSModuleDef* es_module_loader(JSContext* ctx, const char* module_name, void* opaque) {
    (void)opaque;
    
    /* The module_name is already normalized by the normalizer */
    /* Try to open it directly first */
    FILE* f = fopen(module_name, "r");
    if (f) {
        fclose(f);
    }
    
    /* Resolve the module path */
    char* path = resolve_module_path(module_name, g_current_dir);
    if (!path) {
        JS_ThrowReferenceError(ctx, "Could not load module '%s'", module_name);
        return NULL;
    }
    
    /* Read file */
    size_t code_len;
    char* code = read_file(path, &code_len);
    if (!code) {
        free(path);
        JS_ThrowReferenceError(ctx, "Could not read module '%s'", module_name);
        return NULL;
    }
    
    /* Save current directory and set new context */
    char* saved_dir = g_current_dir;
    g_current_dir = get_dirname(path);
    
    /* Compile as ES module */
    JSValue func_val = JS_Eval(ctx, code, code_len, path, 
                                JS_EVAL_TYPE_MODULE | JS_EVAL_FLAG_COMPILE_ONLY);
    
    free(code);
    free(g_current_dir);
    g_current_dir = saved_dir;
    
    if (JS_IsException(func_val)) {
        free(path);
        return NULL;
    }
    
    /* The result is a function that returns the module object */
    JSModuleDef* m = (JSModuleDef*)JS_VALUE_GET_PTR(func_val);
    JS_FreeValue(ctx, func_val);  /* Just decrements ref count, module is kept */
    
    free(path);
    return m;
}

/* Module name normalizer */
static char* es_module_normalize(JSContext* ctx, const char* module_base_name,
                                 const char* module_name, void* opaque) {
    (void)ctx;
    (void)opaque;
    
    /* Update current directory based on base name */
    if (module_base_name && module_base_name[0]) {
        if (g_current_dir) free(g_current_dir);
        g_current_dir = get_dirname(module_base_name);
    }
    
    char* path = resolve_module_path(module_name, g_current_dir);
    if (!path) {
        /* Return the original name if we can't resolve it */
        return strdup(module_name);
    }
    
    /* Normalize the path (remove ./ and ../) */
    char* normalized = normalize_path(path);
    free(path);
    return normalized;
}

void qjs_setup_es_modules(JSContext* ctx) {
    JSRuntime* rt = JS_GetRuntime(ctx);
    JS_SetModuleLoaderFunc(rt, es_module_normalize, es_module_loader, NULL);
}

/* Evaluate ES module - returns undefined on success or exception */
JSValue qjs_eval_module(JSContext* ctx, const char* input, size_t len, const char* filename) {
    /* Compile the module */
    JSValue val = JS_Eval(ctx, input, len, filename, 
                          JS_EVAL_TYPE_MODULE | JS_EVAL_FLAG_COMPILE_ONLY);
    
    if (JS_IsException(val)) {
        return val;
    }
    
    /* Instantiate and evaluate the module */
    if (JS_ResolveModule(ctx, val) < 0) {
        JS_FreeValue(ctx, val);
        return JS_EXCEPTION;
    }
    
    /* Evaluate module - returns promise or undefined */
    JSValue ret = JS_EvalFunction(ctx, val);
    return ret;
}

/* Dynamic import support */
static JSValue js_dynamic_import(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    if (argc < 1) {
        return JS_ThrowTypeError(ctx, "import() requires a module specifier");
    }
    
    const char* specifier = JS_ToCString(ctx, argv[0]);
    if (!specifier) {
        return JS_EXCEPTION;
    }
    
    /* For now, return a Promise-like object - full Promise support needed */
    /* This is a placeholder - real implementation needs Promise support */
    JSValue result = JS_NewObject(ctx);
    JSValue exports = js_load_module(ctx, this_val, argc, argv);
    
    if (JS_IsException(exports)) {
        JS_FreeCString(ctx, specifier);
        JS_FreeValue(ctx, result);
        return exports;
    }
    
    /* Store exports in the result object as 'default' and spread */
    JS_SetPropertyStr(ctx, result, "default", exports);
    
    JS_FreeCString(ctx, specifier);
    return result;
}

void qjs_setup_dynamic_import(JSContext* ctx) {
    /* Add import() function - requires Promise support for full spec compliance */
    JSValue global = JS_GetGlobalObject(ctx);
    JSValue import_fn = JS_NewCFunction(ctx, js_dynamic_import, "__import", 1);
    JS_SetPropertyStr(ctx, global, "__import", import_fn);
    JS_FreeValue(ctx, global);
}

/* ==================== Promise Job Processing ==================== */

/* Execute all pending promise jobs */
int qjs_execute_pending_jobs(JSRuntime* rt) {
    int executed = 0;
    JSContext* ctx = NULL;
    
    while (JS_IsJobPending(rt)) {
        int err = JS_ExecutePendingJob(rt, &ctx);
        if (err < 0) {
            /* Exception occurred - you may want to handle it */
            break;
        }
        executed++;
    }
    
    return executed;
}

/* Check if there are pending promise jobs */
int qjs_is_job_pending(JSRuntime* rt) {
    return JS_IsJobPending(rt);
}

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


/* ==================== Bytecode Caching ==================== */

#include <sys/stat.h>

/* Cache directory - can be set at runtime */
static char* g_cache_dir = NULL;

void qjs_set_cache_dir(const char* dir) {
    if (g_cache_dir) free(g_cache_dir);
    g_cache_dir = strdup(dir);
}

/* Get cache file path for a source file */
static char* get_cache_path(const char* source_path) {
    if (!g_cache_dir) return NULL;
    
    /* Create cache filename by replacing / with _ and adding .qbc extension */
    size_t len = strlen(g_cache_dir) + strlen(source_path) + 10;
    char* cache_path = malloc(len);
    
    strcpy(cache_path, g_cache_dir);
    strcat(cache_path, "/");
    
    /* Append source path with / replaced by _ */
    const char* src = source_path;
    char* dst = cache_path + strlen(cache_path);
    while (*src) {
        if (*src == '/') *dst = '_';
        else *dst = *src;
        src++;
        dst++;
    }
    *dst = '\0';
    strcat(cache_path, ".qbc");
    
    return cache_path;
}

/* Check if cache is valid (newer than source) */
static int is_cache_valid(const char* cache_path, const char* source_path) {
    struct stat cache_stat, source_stat;
    
    if (stat(cache_path, &cache_stat) != 0) return 0;
    if (stat(source_path, &source_stat) != 0) return 0;
    
    return cache_stat.st_mtime > source_stat.st_mtime;
}

/* Compile source to bytecode and save to cache */
uint8_t* qjs_compile_to_bytecode(JSContext* ctx, const char* source, size_t source_len, 
                                  const char* filename, int flags, size_t* out_len) {
    /* Compile the source */
    JSValue obj = JS_Eval(ctx, source, source_len, filename, 
                          flags | JS_EVAL_FLAG_COMPILE_ONLY);
    
    if (JS_IsException(obj)) {
        return NULL;
    }
    
    /* Write to bytecode */
    uint8_t* bytecode = JS_WriteObject(ctx, out_len, obj, JS_WRITE_OBJ_BYTECODE);
    
    JS_FreeValue(ctx, obj);
    return bytecode;
}

/* Execute bytecode */
JSValue qjs_execute_bytecode(JSContext* ctx, const uint8_t* bytecode, size_t len, const char* filename) {
    JSValue obj = JS_ReadObject(ctx, bytecode, len, JS_READ_OBJ_BYTECODE);
    
    if (JS_IsException(obj)) {
        return obj;
    }
    
    /* For modules, need to resolve before evaluating */
    if (JS_VALUE_GET_TAG(obj) == JS_TAG_MODULE) {
        if (JS_ResolveModule(ctx, obj) < 0) {
            JS_FreeValue(ctx, obj);
            return JS_EXCEPTION;
        }
    }
    
    JSValue ret = JS_EvalFunction(ctx, obj);
    return ret;
}

/* Compile and cache, or load from cache if valid */
JSValue qjs_compile_and_cache(JSContext* ctx, const char* source, size_t source_len,
                               const char* filename, int flags) {
    char* cache_path = get_cache_path(filename);
    if (!cache_path) {
        /* No cache dir, just compile and run */
        JSValue obj = JS_Eval(ctx, source, source_len, filename, flags);
        return obj;
    }
    
    /* Try to load from cache */
    if (is_cache_valid(cache_path, filename)) {
        size_t bytecode_len;
        uint8_t* bytecode = read_file(cache_path, &bytecode_len);
        
        if (bytecode) {
            JSValue ret = qjs_execute_bytecode(ctx, bytecode, bytecode_len, filename);
            free(bytecode);
            free(cache_path);
            return ret;
        }
    }
    
    /* Compile to bytecode */
    size_t bytecode_len;
    uint8_t* bytecode = qjs_compile_to_bytecode(ctx, source, source_len, filename, flags, &bytecode_len);
    
    if (!bytecode) {
        free(cache_path);
        return JS_EXCEPTION;
    }
    
    /* Save bytecode to cache */
    FILE* f = fopen(cache_path, "wb");
    if (f) {
        fwrite(bytecode, 1, bytecode_len, f);
        fclose(f);
    }
    
    /* Execute bytecode */
    JSValue ret = qjs_execute_bytecode(ctx, bytecode, bytecode_len, filename);
    
    js_free(ctx, bytecode);
    free(cache_path);
    return ret;
}

/* ==================== Runtime Context Utility ==================== */

/* Get runtime pointer from context */
JSRuntime* qjs_get_runtime_ptr_from_context(JSContext* ctx) {
    return JS_GetRuntime(ctx);
}

/* Parse JSON */
JSValue qjs_parse_json(JSContext* ctx, const char* buf, size_t buf_len, const char* filename) {
    return JS_ParseJSON(ctx, buf, buf_len, filename);
}

/* Create a new boolean value */
JSValue qjs_new_bool(JSContext* ctx, int val) {
    return JS_NewBool(ctx, val);
}

/* Define property on array */
int qjs_define_property_value_uint32(JSContext* ctx, JSValue this_obj, uint32_t idx, JSValue val, int flags) {
    return JS_DefinePropertyValueUint32(ctx, this_obj, idx, val, flags);
}

/* Throw an exception */
JSValue qjs_throw(JSContext* ctx, JSValue obj) {
    return JS_Throw(ctx, obj);
}
