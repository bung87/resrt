// Test script for ReScript Runtime

console.log("=== Running test_script.js ===");

// Test console
console.log("1. Testing console output");
console.log("   Hello from", "JavaScriptCore!");

// Test Caml_array
console.log("2. Testing Caml_array");
var arr = [1, 2, 3, 4, 5];
var sub = Caml_array.caml_array_sub(arr, 1, 3);
console.log("   Original:", arr);
console.log("   Sub [1:3]:", sub);

var arr2 = [6, 7, 8];
var concat = Caml_array.caml_array_concat([arr, arr2]);
console.log("   Concatenated:", concat);

// Test Caml_obj
console.log("3. Testing Caml_obj");
var obj1 = { name: "test", value: 42 };
var obj2 = { name: "test", value: 42 };
var obj3 = { name: "other", value: 42 };

console.log("   obj1 == obj2:", Caml_obj.caml_obj_equal(obj1, obj2));
console.log("   obj1 == obj3:", Caml_obj.caml_obj_equal(obj1, obj3));

var dup = Caml_obj.caml_obj_dup(obj1);
console.log("   Dup equal:", Caml_obj.caml_obj_equal(obj1, dup));

// Test Caml_string
console.log("4. Testing Caml_string");
var s1 = "Hello";
var s2 = "World";
var concat_str = Caml_string.caml_string_concat(s1, s2);
console.log("   Concatenated:", concat_str);
console.log("   Compare 'abc' vs 'def':", Caml_string.caml_string_compare("abc", "def"));
console.log("   Equal 'test' vs 'test':", Caml_string.caml_string_equal("test", "test"));

console.log("=== All tests completed! ===");
