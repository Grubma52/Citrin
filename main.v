module main

import os

fn main() {
	args := os.args

	if args.len > 2 {
		eprintln('usage: ${args[0]} [file|-]')
		exit(1)
	}

	mut source := ''
	if args.len == 2 && args[1] != '-' {
		source = os.read_file(args[1]) or {
			eprintln('error: cannot read `${args[1]}`: ${err}')
			exit(1)
		}
	} else {
		source = os.get_raw_lines().join('\n')
	}

	run_source(source) or {
		eprintln('error: ${err}')
		exit(1)
	}
}

fn run_source(source string) !Value {
	mut lexer := new_lexer(source)
	tokens := lexer.tokenize()!
	program := parse_source(tokens)!
	return eval_program(program)!
}
