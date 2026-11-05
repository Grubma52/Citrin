module main

import math
import strconv

enum ValueKind {
	null
	number
	string
	boolean
	symbol
	object
}

@[heap]
struct Object {
mut:
	fields map[string]Value
}

struct Value {
mut:
	kind    ValueKind
	num     f64
	text    string
	boolean bool
	object  &Object = unsafe { nil }
}

fn null_value() Value {
	return Value{
		kind: .null
	}
}

fn number_value(num f64) Value {
	return Value{
		kind: .number
		num: num
	}
}

fn string_value(text string) Value {
	return Value{
		kind: .string
		text: text
	}
}

fn boolean_value(boolean bool) Value {
	return Value{
		kind: .boolean
		boolean: boolean
	}
}

fn symbol_value(text string) Value {
	return Value{
		kind: .symbol
		text: text
	}
}

fn object_value(object &Object) Value {
	return Value{
		kind: .object
		object: object
	}
}

fn eval_program(program Program) !Value {
	mut environment := &Object{}
	mut result := null_value()

	for id in program.body {
		result = eval_node(program.nodes, id, mut environment)!
	}

	return result
}

fn eval_node(nodes []Node, id int, mut environment &Object) !Value {
	node := nodes[id]

	match node.kind {
		.number {
			return number_value(node.num)
		}
		.string_lit {
			return string_value(node.text)
		}
		.symbol {
			return symbol_value(node.text)
		}
		.boolean {
			return boolean_value(node.boolean)
		}
		.variable {
			if node.name == 'this' {
				return object_value(environment)
			}
			key := key_id(symbol_value(node.name))
			if key in environment.fields {
				return environment.fields[key] or { null_value() }
			}
			return error('undefined variable `${node.name}` at line ${node.line}')
		}
		.assign {
			value := eval_node(nodes, node.left, mut environment)!
			environment.fields[key_id(symbol_value(node.name))] = value
			return value
		}
		.index {
			object := eval_node(nodes, node.left, mut environment)!
			key := eval_node(nodes, node.right, mut environment)!
			if object.kind != .object {
				return error('cannot index `${value_type(object)}` at line ${node.line}')
			}
			field_id := key_id(key)
			if field_id !in object.object.fields {
				return error('undefined field `${format_value(key)}` at line ${node.line}')
			}
			return object.object.fields[field_id] or { null_value() }
		}
		.index_assign {
			mut object := eval_node(nodes, node.left, mut environment)!
			key := eval_node(nodes, node.right, mut environment)!
			value := eval_node(nodes, node.value, mut environment)!
			if object.kind != .object {
				return error('cannot index `${value_type(object)}` at line ${node.line}')
			}
			object.object.fields[key_id(key)] = value
			return value
		}
		.unary {
			value := eval_node(nodes, node.left, mut environment)!
			match node.op {
				.minus {
					if value.kind != .number {
						return error('`-` expects a number at line ${node.line}')
					}
					return number_value(-value.num)
				}
				.plus {
					if value.kind != .number {
						return error('`+` expects a number at line ${node.line}')
					}
					return value
				}
				.bang {
					if value.kind != .boolean {
						return error('`!` expects a boolean at line ${node.line}')
					}
					return boolean_value(!value.boolean)
				}
				else {
					return error('invalid unary operator at line ${node.line}')
				}
			}
		}
		.binary {
			left := eval_node(nodes, node.left, mut environment)!

			if node.op == .and_and {
				if left.kind != .boolean {
					return error('`&&` expects booleans at line ${node.line}')
				}
				if !left.boolean {
					return boolean_value(false)
				}
				right := eval_node(nodes, node.right, mut environment)!
				if right.kind != .boolean {
					return error('`&&` expects booleans at line ${node.line}')
				}
				return boolean_value(right.boolean)
			}
			if node.op == .or_or {
				if left.kind != .boolean {
					return error('`||` expects booleans at line ${node.line}')
				}
				if left.boolean {
					return boolean_value(true)
				}
				right := eval_node(nodes, node.right, mut environment)!
				if right.kind != .boolean {
					return error('`||` expects booleans at line ${node.line}')
				}
				return boolean_value(right.boolean)
			}

			right := eval_node(nodes, node.right, mut environment)!

			match node.op {
				.plus {
					return arithmetic(left, right, node.op, node.line)!
				}
				.minus {
					return arithmetic(left, right, node.op, node.line)!
				}
				.star {
					return arithmetic(left, right, node.op, node.line)!
				}
				.slash {
					if left.kind != .number || right.kind != .number {
						return error('`/` expects numbers at line ${node.line}')
					}
					if right.num == 0 {
						return error('division by zero at line ${node.line}')
					}
					return number_value(left.num / right.num)
				}
				.eq_eq {
					return boolean_value(values_equal(left, right))
				}
				.bang_eq {
					return boolean_value(!values_equal(left, right))
				}
				.lt {
					return boolean_value(compare_values(left, right, node.line)! < 0)
				}
				.gt {
					return boolean_value(compare_values(left, right, node.line)! > 0)
				}
				.lt_eq {
					return boolean_value(compare_values(left, right, node.line)! <= 0)
				}
				.gt_eq {
					return boolean_value(compare_values(left, right, node.line)! >= 0)
				}
				else {
					return error('invalid binary operator at line ${node.line}')
				}
			}
		}
		.block {
			mut block_environment := &Object{}
			mut result := null_value()
			for statement in node.body {
				result = eval_node(nodes, statement, mut block_environment)!
			}
			return result
		}
		.expr_block {
			mut result := null_value()
			for statement in node.body {
				result = eval_node(nodes, statement, mut environment)!
			}
			return result
		}
		.puts {
			value := eval_node(nodes, node.left, mut environment)!
			println(format_value(value))
			return symbol_value('ok')
		}
	}
}

fn arithmetic(left Value, right Value, op TokenKind, line int) !Value {
	if left.kind != .number || right.kind != .number {
		return error('`${token_name(op)}` expects numbers at line ${line}')
	}
	match op {
		.plus {
			return number_value(left.num + right.num)
		}
		.minus {
			return number_value(left.num - right.num)
		}
		.star {
			return number_value(left.num * right.num)
		}
		else {
			return error('invalid arithmetic operator at line ${line}')
		}
	}
}

fn values_equal(left Value, right Value) bool {
	if left.kind != right.kind {
		return false
	}
	match left.kind {
		.null {
			return true
		}
		.number {
			return left.num == right.num
		}
		.string {
			return left.text == right.text
		}
		.symbol {
			return left.text == right.text
		}
		.boolean {
			return left.boolean == right.boolean
		}
		.object {
			return left.object == right.object
		}
	}
}

fn compare_values(left Value, right Value, line int) !int {
	if left.kind == .number && right.kind == .number {
		if left.num < right.num {
			return -1
		}
		if left.num > right.num {
			return 1
		}
		return 0
	}
	if left.kind == .string && right.kind == .string {
		if left.text < right.text {
			return -1
		}
		if left.text > right.text {
			return 1
		}
		return 0
	}
	return error('cannot compare `${value_type(left)}` and `${value_type(right)}` at line ${line}')
}

fn key_id(key Value) string {
	match key.kind {
		.null {
			return 'n'
		}
		.number {
			return 'd:${format_number(key.num)}'
		}
		.string {
			return 's:${key.text}'
		}
		.boolean {
			return if key.boolean { 'b:true' } else { 'b:false' }
		}
		.symbol {
			return 'y:${key.text}'
		}
		.object {
			return 'o:${ptr_str(key.object)}'
		}
	}
}

fn key_from_id(id string) Value {
	if id == 'n' {
		return null_value()
	}
	if id.len >= 2 {
		rest := id[2..]
		match id[0] {
			`d` {
				return number_value(rest.f64())
			}
			`s` {
				return string_value(rest)
			}
			`b` {
				return boolean_value(rest == 'true')
			}
			`y` {
				return symbol_value(rest)
			}
			else {}
		}
	}
	return symbol_value('object')
}

fn value_type(value Value) string {
	match value.kind {
		.null {
			return 'null'
		}
		.number {
			return 'number'
		}
		.string {
			return 'string'
		}
		.boolean {
			return 'boolean'
		}
		.symbol {
			return 'symbol'
		}
		.object {
			return 'object'
		}
	}
}

fn format_value(value Value) string {
	return format_value_depth(value, 0)
}

fn format_value_depth(value Value, depth int) string {
	match value.kind {
		.null {
			return 'null'
		}
		.number {
			return format_number(value.num)
		}
		.string {
			return value.text
		}
		.symbol {
			return ':${value.text}'
		}
		.boolean {
			return if value.boolean { 'true' } else { 'false' }
		}
		.object {
			if depth >= 3 {
				return '{...}'
			}
			mut parts := []string{}
			for id, field in value.object.fields {
				key := key_from_id(id)
				parts << '${format_value_depth(key, depth + 1)}: ${format_value_depth(field, depth + 1)}'
			}
			parts.sort()
			return '{ ${parts.join(', ')} }'
		}
	}
}

fn format_number(num f64) string {
	if num == 0 {
		return '0'
	}
	if num == math.round(num) && math.abs(num) < 1e15 {
		return '${i64(num)}'
	}
	return unsafe { strconv.v_sprintf('%.12g', num) }
}
