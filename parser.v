module main

enum NodeKind {
	number
	string_lit
	symbol
	boolean
	variable
	unary
	binary
	assign
	index
	index_assign
	block
	expr_block
	puts
}

struct Node {
	kind    NodeKind
	op      TokenKind
	name    string
	text    string
	num     f64
	boolean bool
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

	for p.cur().kind == .lbracket {
		p.advance()
		key := p.parse_expression()!
		p.expect(.rbracket)!
		left = p.add_node(Node{
			kind: .index
			left: left
			right: key
			line: p.nodes[left].line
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
		.ident {
			p.advance()
			return p.add_node(Node{
				kind: .variable
				name: token.text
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
			p.advance()
			body := p.parse_body(.rbrace)!
			p.expect(.rbrace)!
			return p.add_node(Node{
				kind: .block
				body: body
				line: token.line
			})
		}
		.puts {
			p.advance()
			argument := p.parse_expression()!
			return p.add_node(Node{
				kind: .puts
				left: argument
				line: token.line
			})
		}
		else {
			return error('unexpected ${token_name(token.kind)} at line ${token.line}')
		}
	}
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
		.ident {
			return 'identifier'
		}
		.puts {
			return '`puts`'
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
