// Option and Result types
let divide = (a, b) => {
  if b == 0 {
    None
  } else {
    Some(a / b)
  }
}

let result1 = divide(10, 2)
let result2 = divide(10, 0)

switch result1 {
| Some(n) => Js.log("10 / 2 = " ++ Belt.Int.toString(n))
| None => Js.log("Cannot divide")
}

switch result2 {
| Some(n) => Js.log("10 / 0 = " ++ Belt.Int.toString(n))
| None => Js.log("Cannot divide by zero!")
}

// Result type
type calcResult<'ok, 'err> =
  | Ok('ok)
  | Error('err)

let safeDivide = (a, b) => {
  if b == 0 {
    Error("Division by zero")
  } else {
    Ok(a / b)
  }
}

let r1 = safeDivide(20, 4)
let r2 = safeDivide(20, 0)

switch r1 {
| Ok(n) => Js.log("Success: " ++ Belt.Int.toString(n))
| Error(msg) => Js.log("Error: " ++ msg)
}

switch r2 {
| Ok(n) => Js.log("Success: " ++ Belt.Int.toString(n))
| Error(msg) => Js.log("Error: " ++ msg)
}
