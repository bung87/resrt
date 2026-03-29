// Math operations that exercise primitives
let add = (a, b) => a + b
let multiply = (a, b) => a * b

// Factorial using recursion
let rec factorial = n => {
  if n <= 1 {
    1
  } else {
    n * factorial(n - 1)
  }
}

// Fibonacci
let rec fibonacci = n => {
  if n <= 1 {
    n
  } else {
    fibonacci(n - 1) + fibonacci(n - 2)
  }
}

Js.log2("Factorial of 5:", factorial(5))
Js.log2("Fibonacci of 10:", fibonacci(10))
