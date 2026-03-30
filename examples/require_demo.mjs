// Require (CommonJS) Module Loading Demo

console.log('=== Module Loading Demo ===');

// Require a local module (relative path)
const utils = require('./npm_modules/utils');

console.log('Utils loaded:', typeof utils);
console.log('capitalize("hello"):', utils.capitalize('hello'));
console.log('randomInt(1, 100):', utils.randomInt(1, 100));

// Require built-in modules
const fs = require('fs');
console.log('fs module:', typeof fs);
console.log('fs.readFileSync exists:', typeof fs.readFileSync);

const http = require('http');
console.log('http module:', typeof http);

console.log('=== Demo Complete ===');
