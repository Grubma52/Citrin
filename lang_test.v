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

fn test_puts_returns_its_argument() {
	assert close(eval_ok('puts 7').num, 7.0)
}

fn test_empty_programs_and_blocks_are_null() {
	assert eval_ok('').is_null
	assert eval_ok('{ }').is_null
}

fn test_errors() {
	assert eval_error('1 / 0').contains('division by zero')
	assert eval_error('a + 1').contains('undefined variable')
	assert eval_error('1 +').contains('unexpected')
	assert eval_error('{ 1').contains('expected')
}
