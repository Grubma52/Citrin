module main

enum NodeKind {
	number
	string_lit
	symbol
	boolean
	null_lit
	variable
	unary
	binary
	assign
	index
	index_assign
	block
	expr_block
	function
	call
}

struct Node {
	kind    NodeKind
	op      TokenKind
	name    string
	text    string
	num     f64
	boolean bool
	outer   bool
	global  bool
	params  []string
	left    int
	right   int
	value   int
	body    []int
	line    int
}

struct Program {
	nodes []Node
	body  []int
}

struct Parser {
	tokens []Token
mut:
	pos   int
	nodes []Node
}

fn new_parser(tokens []Token) Parser {
	return Parser{
		tokens: tokens
	}
}

fn parse_source(tokens []Token) !Program {
	mut p := new_parser(tokens)
	body := p.parse_body(.eof)!
	if p.cur().kind != .eof {
		return error('unexpected ${token_name(p.cur().kind)} at line ${p.cur().line}')
	}
	return Program{
		nodes: p.nodes
		body: body
	}
}

fn (mut p Parser) parse_body(end TokenKind) ![]int {
	mut body := []int{}
	p.skip_separators()

	for p.cur().kind != end && p.cur().kind != .eof {
		if p.cur().kind == .rbrace {
			return error('unexpected `}` at line ${p.cur().line}')
		}

		body << p.parse_expression()!

		if p.cur().kind == .separator {
			p.skip_separators()
		} else if p.cur().kind != end && p.cur().kind != .eof {
			return error('expected a newline, `;`, or `}` before ${token_name(p.cur().kind)} at line ${p.cur().line}')
		}
	}

	return body
}

fn (mut p Parser) parse_expression() !int {
	return p.parse_assignment()
}

fn (mut p Parser) parse_assignment() !int {
	left := p.parse_or()!

	if p.cur().kind != .assign {
		return left
	}

	op := p.advance()
	value := p.parse_assignment()!
	target := p.nodes[left]

	match target.kind {
		.variable {
			return p.add_node(Node{
				kind: .assign
				name: target.name
				outer: target.outer
				global: target.global
				left: value
				line: op.line
			})
		}
		.index {
			return p.add_node(Node{
				kind: .index_assign
				left: target.left
				right: target.right
				value: value
				line: op.line
			})
		}
		else {
			return error('invalid assignment target at line ${op.line}')
		}
	}
}

fn (mut p Parser) parse_or() !int {
	mut left := p.parse_and()!

	for p.cur().kind == .or_or {
		op := p.advance()
		right := p.parse_and()!
		left = p.add_node(Node{
			kind: .binary
			op: op.kind
			left: left
			right: right
			line: op.line
		})
	}

	return left
}

fn (mut p Parser) parse_and() !int {
	mut left := p.parse_equality()!

	for p.cur().kind == .and_and {
		op := p.advance()
		right := p.parse_equality()!
		left = p.add_node(Node{
			kind: .binary
			op: op.kind
			left: left
			right: right
			line: op.line
		})
	}

	return left
}

fn (mut p Parser) parse_equality() !int {
	mut left := p.parse_comparison()!

	for p.cur().kind == .eq_eq || p.cur().kind == .bang_eq {
		op := p.advance()
		right := p.parse_comparison()!
		left = p.add_node(Node{
			kind: .binary
			op: op.kind
			left: left
			right: right
			line: op.line
		})
	}

	return left
}

fn (mut p Parser) parse_comparison() !int {
	mut left := p.parse_additive()!

	for p.cur().kind == .lt || p.cur().kind == .gt || p.cur().kind == .lt_eq || p.cur().kind == .gt_eq {
		op := p.advance()
		right := p.parse_additive()!
		left = p.add_node(Node{
			kind: .binary
			op: op.kind
			left: left
			right: right
			line: op.line
		})
	}

	return left
}

fn (mut p Parser) parse_additive() !int {
	mut left := p.parse_multiplicative()!

	for p.cur().kind == .plus || p.cur().kind == .minus {
		op := p.advance()
		right := p.parse_multiplicative()!
		left = p.add_node(Node{
			kind: .binary
			op: op.kind
			left: left
			right: right
			line: op.line
		})
	}

	return left
}

fn (mut p Parser) parse_multiplicative() !int {
	mut left := p.parse_unary()!

	for p.cur().kind == .star || p.cur().kind == .slash {
		op := p.advance()
		right := p.parse_unary()!
		left = p.add_node(Node{
			kind: .binary
			op: op.kind
			left: left
			right: right
			line: op.line
		})
	}

	return left
}

fn (mut p Parser) parse_unary() !int {
	if p.cur().kind == .plus || p.cur().kind == .minus || p.cur().kind == .bang {
		op := p.advance()
		operand := p.parse_unary()!
		return p.add_node(Node{
			kind: .unary
			op: op.kind
			left: operand
			line: op.line
		})
	}

	return p.parse_postfix()
}

fn (mut p Parser) parse_postfix() !int {
	mut left := p.parse_primary()!

	for {
		if p.cur().kind == .lbracket {
			p.advance()
			key := p.parse_expression()!
			p.expect(.rbracket)!
			left = p.add_node(Node{
				kind: .index
				left: left
				right: key
				line: p.nodes[left].line
			})
			continue
		}
		if p.cur().kind == .lparen {
			call_token := p.advance()
			mut args := []int{}
			p.skip_separators()
			for p.cur().kind != .rparen {
				args << p.parse_expression()!
				if p.cur().kind == .comma {
					p.advance()
					p.skip_separators()
				} else {
					break
				}
			}
			p.expect(.rparen)!
			left = p.add_node(Node{
				kind: .call
				left: left
				body: args
				line: call_token.line
			})
			continue
		}
		if p.cur().kind == .dollar {
			call_token := p.advance()
			left = p.add_node(Node{
				kind: .call
				left: left
				line: call_token.line
			})
			continue
		}
		break
	}

	if starts_command_argument(p.cur().kind) {
		call_token := p.cur()
		mut args := []int{}
		args << p.parse_expression()!
		for p.cur().kind == .comma {
			p.advance()
			p.skip_separators()
			if !starts_command_argument(p.cur().kind) {
				break
			}
			args << p.parse_expression()!
		}
		left = p.add_node(Node{
			kind: .call
			left: left
			body: args
			line: call_token.line
		})
	}

	return left
}

fn (mut p Parser) parse_primary() !int {
	token := p.cur()

	match token.kind {
		.number {
			p.advance()
			return p.add_node(Node{
				kind: .number
				num: token.num
				line: token.line
			})
		}
		.string_lit {
			p.advance()
			return p.add_node(Node{
				kind: .string_lit
				text: token.text
				line: token.line
			})
		}
		.symbol {
			p.advance()
			return p.add_node(Node{
				kind: .symbol
				text: token.text
				line: token.line
			})
		}
		.boolean {
			p.advance()
			return p.add_node(Node{
				kind: .boolean
				boolean: token.text == 'true'
				line: token.line
			})
		}
		.null_lit {
			p.advance()
			return p.add_node(Node{
				kind: .null_lit
				line: token.line
			})
		}
		.ident {
			p.advance()
			return p.add_node(Node{
				kind: .variable
				name: token.text
				line: token.line
			})
		}
		.dotdot {
			p.advance()
			name_token := p.expect(.ident)!
			return p.add_node(Node{
				kind: .variable
				name: name_token.text
				outer: true
				line: token.line
			})
		}
		.tilde {
			p.advance()
			name_token := p.cur()
			if name_token.kind != .ident {
				return error('expected a global variable name after `~` at line ${token.line}')
			}
			p.advance()
			return p.add_node(Node{
				kind: .variable
				name: name_token.text
				global: true
				line: token.line
			})
		}
		.lparen {
			p.advance()
			body := p.parse_body(.rparen)!
			p.expect(.rparen)!
			if body.len == 1 {
				return body[0]
			}
			return p.add_node(Node{
				kind: .expr_block
				body: body
				line: token.line
			})
		}
		.lbrace {
			if p.is_hash_literal() {
				return p.parse_hash(token.line)!
			}
			p.advance()
			body := p.parse_body(.rbrace)!
			p.expect(.rbrace)!
			return p.add_node(Node{
				kind: .block
				body: body
				line: token.line
			})
		}
		.lbracket {
			return p.parse_array(token.line)!
		}
		.pipe {
			return p.parse_pipe_expression(token.line)!
		}
		.def {
			return p.parse_function(token.line)!
		}
		else {
			return error('unexpected ${token_name(token.kind)} at line ${token.line}')
		}
	}
}

fn starts_command_argument(kind TokenKind) bool {
	return match kind {
		.number, .string_lit, .symbol, .boolean, .null_lit, .ident, .def, .dotdot, .tilde, .lparen, .lbrace, .lbracket, .pipe, .bang {
			true
		}
		else {
			false
		}
	}
}

fn is_hash_key(kind TokenKind) bool {
	return kind == .string_lit || kind == .symbol || kind == .ident || kind == .null_lit || kind == .number
}

fn (p &Parser) is_hash_literal() bool {
	if p.cur().kind != .lbrace {
		return false
	}
	mut offset := 1
	for p.peek(offset).kind == .separator {
		offset++
	}
	return is_hash_key(p.peek(offset).kind) && p.peek(offset + 1).kind == .colon
}

fn (mut p Parser) this_node(line int) int {
	return p.add_node(Node{
		kind: .variable
		name: 'this'
		line: line
	})
}

fn (mut p Parser) parse_hash(line int) !int {
	p.expect(.lbrace)!
	p.skip_separators()
	mut body := []int{}

	for p.cur().kind != .rbrace {
		key_token := p.cur()
		mut key := 0
		match key_token.kind {
			.string_lit {
				p.advance()
				key = p.add_node(Node{
					kind: .string_lit
					text: key_token.text
					line: key_token.line
				})
			}
			.symbol {
				p.advance()
				key = p.add_node(Node{
					kind: .symbol
					text: key_token.text
					line: key_token.line
				})
			}
			.ident, .null_lit {
				p.advance()
				key = p.add_node(Node{
					kind: .symbol
					text: key_token.text
					line: key_token.line
				})
			}
			.number {
				p.advance()
				key = p.add_node(Node{
					kind: .number
					num: key_token.num
					line: key_token.line
				})
			}
			else {
				return error('expected a hash key at line ${key_token.line}')
			}
		}

		p.expect(.colon)!
		value := p.parse_expression()!
		this := p.this_node(key_token.line)
		body << p.add_node(Node{
			kind: .index_assign
			left: this
			right: key
			value: value
			line: key_token.line
		})

		if p.cur().kind == .comma {
			p.advance()
			p.skip_separators()
		} else if p.cur().kind == .separator {
			p.skip_separators()
		} else {
			break
		}
	}

	p.expect(.rbrace)!
	body << p.this_node(line)
	return p.add_node(Node{
		kind: .block
		body: body
		line: line
	})
}

fn (mut p Parser) parse_array(line int) !int {
	p.expect(.lbracket)!
	p.skip_separators()
	mut body := []int{}
	mut index := 1

	for p.cur().kind != .rbracket {
		value := p.parse_expression()!
		key := p.add_node(Node{
			kind: .number
			num: f64(index)
			line: line
		})
		this := p.this_node(line)
		body << p.add_node(Node{
			kind: .index_assign
			left: this
			right: key
			value: value
			line: line
		})
		index++

		if p.cur().kind == .comma {
			p.advance()
			p.skip_separators()
		} else if p.cur().kind == .separator {
			p.skip_separators()
		} else {
			break
		}
	}

	p.expect(.rbracket)!
	body << p.this_node(line)
	return p.add_node(Node{
		kind: .block
		body: body
		line: line
	})
}

fn (mut p Parser) parse_pipe_expression(line int) !int {
	p.expect(.pipe)!
	p.skip_separators()
	mut body := []int{}
	mut index := 1

	for p.cur().kind != .pipe {
		name_token := p.expect(.ident)!
		key := p.add_node(Node{
			kind: .number
			num: f64(index)
			line: name_token.line
		})
		value := p.add_node(Node{
			kind: .symbol
			text: name_token.text
			line: name_token.line
		})
		this := p.this_node(name_token.line)
		body << p.add_node(Node{
			kind: .index_assign
			left: this
			right: key
			value: value
			line: name_token.line
		})
		index++

		if p.cur().kind == .comma {
			p.advance()
			p.skip_separators()
		} else if p.cur().kind == .separator {
			p.skip_separators()
		} else {
			break
		}
	}

	p.expect(.pipe)!
	body << p.this_node(line)
	return p.add_node(Node{
		kind: .block
		body: body
		line: line
	})
}

fn (mut p Parser) parse_function(line int) !int {
	p.expect(.def)!
	mut params := []string{}

	if p.cur().kind == .pipe {
		p.advance()
		p.skip_separators()
		for p.cur().kind != .pipe {
			name_token := p.expect(.ident)!
			params << name_token.text
			if p.cur().kind == .comma {
				p.advance()
				p.skip_separators()
			} else if p.cur().kind == .separator {
				p.skip_separators()
			} else {
				break
			}
		}
		p.expect(.pipe)!
	}

	p.skip_separators()

	mut body := 0
	if p.cur().kind == .lbrace {
		body = p.parse_primary()!
	} else {
		expression := p.parse_expression()!
		body = p.add_node(Node{
			kind: .block
			body: [expression]
			line: line
		})
	}

	return p.add_node(Node{
		kind: .function
		params: params
		value: body
		line: line
	})
}

fn (mut p Parser) add_node(node Node) int {
	p.nodes << node
	return p.nodes.len - 1
}

fn (mut p Parser) cur() Token {
	return p.tokens[p.pos]
}

fn (mut p Parser) peek(offset int) Token {
	index := p.pos + offset
	if index >= p.tokens.len {
		return p.tokens[p.tokens.len - 1]
	}
	return p.tokens[index]
}

fn (mut p Parser) advance() Token {
	token := p.tokens[p.pos]
	if p.pos < p.tokens.len - 1 {
		p.pos++
	}
	return token
}

fn (mut p Parser) skip_separators() {
	for p.cur().kind == .separator {
		p.advance()
	}
}

fn (mut p Parser) expect(kind TokenKind) !Token {
	if p.cur().kind != kind {
		return error('expected ${token_name(kind)}, got ${token_name(p.cur().kind)} at line ${p.cur().line}')
	}
	return p.advance()
}

fn token_name(kind TokenKind) string {
	match kind {
		.eof {
			return 'end of input'
		}
		.number {
			return 'number'
		}
		.string_lit {
			return 'string'
		}
		.symbol {
			return 'symbol'
		}
		.boolean {
			return 'boolean'
		}
		.null_lit {
			return '`null`'
		}
		.def {
			return '`def`'
		}
		.ident {
			return 'identifier'
		}
		.colon {
			return '`:`'
		}
		.comma {
			return '`,`'
		}
		.pipe {
			return '`|`'
		}
		.dotdot {
			return '`..`'
		}
		.dollar {
			return '`\$`'
		}
		.tilde {
			return '`~`'
		}
		.plus {
			return '`+`'
		}
		.minus {
			return '`-`'
		}
		.star {
			return '`*`'
		}
		.slash {
			return '`/`'
		}
		.bang {
			return '`!`'
		}
		.eq_eq {
			return '`==`'
		}
		.bang_eq {
			return '`!=`'
		}
		.lt {
			return '`<`'
		}
		.gt {
			return '`>`'
		}
		.lt_eq {
			return '`<=`'
		}
		.gt_eq {
			return '`>=`'
		}
		.and_and {
			return '`&&`'
		}
		.or_or {
			return '`||`'
		}
		.lparen {
			return '`(`'
		}
		.rparen {
			return '`)`'
		}
		.lbrace {
			return '`{`'
		}
		.rbrace {
			return '`}`'
		}
		.lbracket {
			return '`[`'
		}
		.rbracket {
			return '`]`'
		}
		.assign {
			return '`=`'
		}
		.separator {
			return 'expression separator'
		}
	}
}
