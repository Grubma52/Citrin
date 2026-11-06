module main

import math

fn close(a f64, b f64) bool {
	return math.abs(a - b) < 1e-9
}

fn eval_ok(source string) Value {
	return run_source(source) or { panic(err.msg()) }
}

fn eval_error(source string) string {
	run_source(source) or { return err.msg() }
	return ''
}

fn test_arithmetic_precedence() {
	assert close(eval_ok('1 + 2 * 3').num, 7.0)
	assert close(eval_ok('(1 + 2) * 3').num, 9.0)
	assert close(eval_ok('10 - 4 / 2').num, 8.0)
}

fn test_assignment_and_parentheses() {
	assert close(eval_ok('a = 3 + 4 * (7 - 5.8)').num, 7.8)
	assert close(eval_ok('a = 2\nb = 3\na + b').num, 5.0)
	assert close(eval_ok('a = b = 4; a + b').num, 8.0)
}

fn test_unary_operators() {
	assert close(eval_ok('-2 * -3').num, 6.0)
	assert close(eval_ok('+5 - -2').num, 7.0)
}

fn test_blocks_return_last_expression() {
	assert close(eval_ok('{ 1 + 2; 3 * 4 }').num, 12.0)
	assert close(eval_ok('a = { 2 + 2 } * 3; a').num, 12.0)
}

fn test_blocks_have_isolated_scope() {
	assert close(eval_ok('a = 1; { a = 2; a }; a').num, 1.0)
	assert eval_error('a = 1; { a }').contains('undefined variable')
}

fn test_puts_returns_ok() {
	result := eval_ok('puts 7')
	assert result.kind == .symbol
	assert result.text == 'ok'
}

fn test_empty_programs_and_blocks_are_null() {
	assert eval_ok('').kind == .null
	assert eval_ok('{ }').kind == .null
}

fn test_strings() {
	assert eval_ok('"Hello"').text == 'Hello'
	assert eval_ok("'Hello'").text == 'Hello'
	assert eval_ok('"line\\nbreak"').text == 'line\nbreak'
	assert eval_ok("'it\\'s'").text == "it's"
	assert eval_error('"a" + 1').contains('expects numbers')
}

fn test_symbols() {
	result := eval_ok(':Symbol')
	assert result.kind == .symbol
	assert result.text == 'Symbol'
	assert eval_ok(':Symbol') == eval_ok(':Symbol')
}

fn test_booleans() {
	assert eval_ok('true').boolean
	assert !eval_ok('false').boolean
	assert !eval_ok('!true').boolean
	assert eval_ok('!!true').boolean
}

fn test_boolean_comparisons() {
	assert eval_ok('1 < 2').boolean
	assert eval_ok('2 > 1').boolean
	assert eval_ok('1 <= 1').boolean
	assert eval_ok('1 >= 1').boolean
	assert eval_ok('1 == 1').boolean
	assert eval_ok('1 != 2').boolean
	assert eval_ok('"a" < "b"').boolean
	assert eval_ok('"a" == "a"').boolean
	assert eval_ok(':a == :a').boolean
	assert eval_ok('true == true').boolean
}

fn test_boolean_logic() {
	assert eval_ok('true && true').boolean
	assert !eval_ok('true && false').boolean
	assert eval_ok('true || false').boolean
	assert !eval_ok('false || false').boolean
	assert eval_error('1 && true').contains('expects booleans')
	assert eval_error('!1').contains('expects a boolean')
}

fn test_env_objects() {
	assert close(eval_ok("{ num = 7; this['Hello'] = 'World'; num }").num, 7.0)
	obj := eval_ok("{ num = 7; this['Hello'] = 'World'; this }")
	assert obj.kind == .object
	assert close(eval_ok("{ num = 7; this['Hello'] = 'World'; this }[:num]").num, 7.0)
	assert eval_ok("{ num = 7; this['Hello'] = 'World'; this }['Hello']").text == 'World'
	assert close(eval_ok('obj = { num = 7; this }; obj[:num]').num, 7.0)
	assert close(eval_ok('this[:x] = 5; x').num, 5.0)
}

fn test_index_assignment() {
	assert close(eval_ok("obj = { this }; obj['a'] = 3; obj['a']").num, 3.0)
	assert close(eval_ok("obj = { this }; obj['a'] = { this }; obj['a']['b'] = 4; obj['a']['b']").num, 4.0)
}

fn test_unscoped_expression_blocks() {
	assert close(eval_ok('(1 + 2; 3 * 4)').num, 12.0)
	assert close(eval_ok('(a = 5; a + 1)').num, 6.0)
	assert close(eval_ok('(a = 5; a + 1); a').num, 5.0)
}

fn test_errors() {
	assert eval_error('1 / 0').contains('division by zero')
	assert eval_error('a + 1').contains('undefined variable')
	assert eval_error('1 +').contains('unexpected')
	assert eval_error('{ 1').contains('expected')
}

fn test_null_literal() {
	result := eval_ok('null')
	assert result.kind == .symbol
	assert result.text == 'null'
}

fn test_array_literals() {
	assert close(eval_ok('[1, 2, 3][1]').num, 1.0)
	assert close(eval_ok('[1, 2, 3][2]').num, 2.0)
	assert close(eval_ok('[1, 2, 3][3]').num, 3.0)
	assert eval_ok('[]').kind == .object
	assert eval_ok('[1, 2, 3]').kind == .object
	assert format_value(eval_ok('[1, 2, 3]')) == '[1, 2, 3]'
}

fn test_hash_literals() {
	assert close(eval_ok('{ "number": 45 }["number"]').num, 45.0)
	assert eval_ok('{ "boolean": true }["boolean"]').boolean
	assert eval_ok('{ "nothing": null }["nothing"]') == eval_ok(':null')
	assert close(eval_ok('h = { "a": 1 }\nh["a"]').num, 1.0)
	assert close(eval_ok('h = {\n "a": 1,\n "b": 2\n}\nh["b"]').num, 2.0)
	assert close(eval_ok('h = { "a": [1, 2], "b": { "c": 3 } }\nh["a"][2] + h["b"]["c"]').num, 5.0)
}

fn test_functions() {
	assert close(eval_ok('add = def |a, b| { a + b }; add(2, 3)').num, 5.0)
	assert close(eval_ok('double = def |x| x * 2; double(4)').num, 8.0)
	assert eval_ok("greet = def { puts 'Hello' }; greet()").kind == .symbol
	assert eval_error('f = def |a| a; f()').contains('expects 1 arguments')
	assert eval_error('f = 3; f()').contains('cannot call')
}

fn test_pipe_argument_list() {
	assert eval_ok('|a, b|').kind == .object
	assert eval_ok('args = |a, b|; args[1] == :a').boolean
	assert eval_ok('args = |a, b|; args[2] == :b').boolean
}

fn test_outer_scope() {
	assert close(eval_ok('val = 4; { ..val + 1 }').num, 5.0)
	assert close(eval_ok('val = 4; { ..val = 7 }; val').num, 7.0)
	assert eval_error('{ ..missing }').contains('undefined variable')
	assert close(eval_ok('x = 10; f = def |y| { ..x + y }; f(5)').num, 15.0)
	assert close(eval_ok('x = 1; f = def { ..x = 2 }; f(); x').num, 2.0)
}

fn test_puts_multiple_and_builtin_value() {
	assert eval_ok('puts 1, 2, 3').kind == .symbol
	assert eval_ok('p = puts; p(1, 2)').kind == .symbol
	assert eval_ok('p = ~puts; p(1, 2)').kind == .symbol
	assert eval_ok("~puts 'Hello', 'World'").kind == .symbol
	assert eval_ok('puts\$').kind == .symbol
	assert eval_ok('puts()').kind == .symbol
	assert eval_ok('~puts\$').kind == .symbol
	assert eval_ok('puts').kind == .function
}

fn test_symbol_and_string_formatting() {
	assert format_value(eval_ok(':hello')) == 'hello'
	assert format_value(eval_ok("'hello'")) == 'hello'
	assert format_value(eval_ok('[:a, :b]')) == '[:a, :b]'
	assert format_value(eval_ok('{ "a": "b" }')) == '{ "a": "b" }'
	assert format_value(eval_ok('{ "a": :b }')) == '{ "a": :b }'
	assert format_value(eval_ok('{ a: 1 }')) == '{ a: 1 }'
	assert format_value(eval_ok('{ "nothing": null }')) == '{ "nothing": :null }'
	assert format_value(eval_ok('{ null: 1 }')) == '{ null: 1 }'
}

fn test_global_variables() {
	assert close(eval_ok('~abc = 69; ~abc').num, 69.0)
	assert close(eval_ok('~this[:abc] = 69; ~abc').num, 69.0)
	assert close(eval_ok('~abc = 69; ~this[:abc]').num, 69.0)
	assert close(eval_ok('abc = 1; ~abc = 2; abc').num, 1.0)
	assert close(eval_ok('abc = 1; ~abc = 2; ~abc').num, 2.0)
	assert eval_ok('~this[:puts]').kind == .function
	assert eval_error('~missing').contains('undefined global variable')
}

fn test_command_calls() {
	assert close(eval_ok('add = def |a, b| { a + b }; add 3, 4').num, 7.0)
	assert close(eval_ok('add = def |a, b| { a + b }; add 1 + 2, 3 * 4').num, 15.0)
	assert eval_ok('f = def { 5 }; f').kind == .function
	assert close(eval_ok('f = def { 5 }; f\$').num, 5.0)
	assert close(eval_ok('f = def |a| { a }; f 7').num, 7.0)
	assert close(eval_ok('~b = 2; f = def |a| { a }; f ~b').num, 2.0)
}
