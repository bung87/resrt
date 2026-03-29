// Data structures
let numbers = [1, 2, 3, 4, 5]
let doubled = Belt.Array.map(numbers, x => x * 2)
let sum = Belt.Array.reduce(numbers, 0, (acc, x) => acc + x)

Js.log2("Numbers:", numbers)
Js.log2("Doubled:", doubled)
Js.log2("Sum:", sum)

// Records
type person = {
  name: string,
  age: int,
}

let john = { name: "John", age: 30 }
let jane = { name: "Jane", age: 25 }

Js.log2("John:", john.name ++ " is " ++ Belt.Int.toString(john.age) ++ " years old")

// Variants
type shape =
  | Circle(float)
  | Rectangle(float, float)
  | Square(float)

let circle = Circle(5.0)
let rectangle = Rectangle(4.0, 6.0)
let square = Square(3.0)

let area = (s: shape) => {
  switch s {
  | Circle(r) => 3.14159 *. r *. r
  | Rectangle(w, h) => w *. h
  | Square(s) => s *. s
  }
}

Js.log2("Circle area:", area(circle))
Js.log2("Rectangle area:", area(rectangle))
Js.log2("Square area:", area(square))
