module main

import math
import strconv

struct Value {
	is_null bool
	num     f64
}

fn null_value() Value {
	return Value{
		is_null: true
	}
}

fn number_value(num f64) Value {
	return Value{
		num: num
	}
}

fn eval_program(program Program) !Value {
	mut environment := map[string]Value{}
	mut result := null_value()

	for id in program.body {
		result = eval_node(program.nodes, id, mut environment)!
	}

	return result
}

fn eval_node(nodes []Node, id int, mut environment map[string]Value) !Value {
	node := nodes[id]

	match node.kind {
		.number {
			return number_value(node.num)
		}
		.variable {
			if node.name in environment {
				return environment[node.name]
			}
			return error('undefined variable `${node.name}` at line ${node.line}')
		}
		.assign {
			value := eval_node(nodes, node.left, mut environment)!
			environment[node.name] = value
			return value
		}
		.unary {
			value := eval_node(nodes, node.left, mut environment)!
			if value.is_null {
				return error('cannot apply `${token_name(node.op)}` to null at line ${node.line}')
			}
			match node.op {
				.minus {
					return number_value(-value.num)
				}
				.plus {
					return value
				}
				else {
					return error('invalid unary operator at line ${node.line}')
				}
			}
		}
		.binary {
			left := eval_node(nodes, node.left, mut environment)!
			right := eval_node(nodes, node.right, mut environment)!
			if left.is_null || right.is_null {
				return error('cannot use null in arithmetic at line ${node.line}')
			}
			match node.op {
				.plus {
					return number_value(left.num + right.num)
				}
				.minus {
					return number_value(left.num - right.num)
				}
				.star {
					return number_value(left.num * right.num)
				}
				.slash {
					if right.num == 0 {
						return error('division by zero at line ${node.line}')
					}
					return number_value(left.num / right.num)
				}
				else {
					return error('invalid binary operator at line ${node.line}')
				}
			}
		}
		.block {
			mut block_environment := map[string]Value{}
			mut result := null_value()
			for statement in node.body {
				result = eval_node(nodes, statement, mut block_environment)!
			}
			return result
		}
		.puts {
			value := eval_node(nodes, node.left, mut environment)!
			println(format_value(value))
			return value
		}
	}
}

fn format_value(value Value) string {
	if value.is_null {
		return 'null'
	}
	return format_number(value.num)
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
