module main

enum TokenKind {
	eof
	number
	ident
	puts
	plus
	minus
	star
	slash
	lparen
	rparen
	lbrace
	rbrace
	assign
	separator
}

struct Token {
	kind TokenKind
	text string
	num  f64
	line int
}

struct Lexer {
	src string
mut:
	pos  int
	line int
}

fn new_lexer(src string) Lexer {
	return Lexer{
		src: src
		line: 1
	}
}

fn (mut l Lexer) tokenize() ![]Token {
	mut tokens := []Token{}

	for l.pos < l.src.len {
		c := l.src[l.pos]

		if c == ` ` || c == `\t` || c == `\r` {
			l.pos++
			continue
		}
		if c == `\n` {
			tokens << Token{
				kind: .separator
				line: l.line
			}
			l.line++
			l.pos++
			continue
		}
		if c == `;` {
			tokens << Token{
				kind: .separator
				line: l.line
			}
			l.pos++
			continue
		}
		if c == `#` {
			for l.pos < l.src.len && l.src[l.pos] != `\n` {
				l.pos++
			}
			continue
		}
		if is_digit(c) {
			tokens << l.read_number()!
			continue
		}
		if is_ident_start(c) {
			tokens << l.read_ident()
			continue
		}

		line := l.line
		l.pos++
		match c {
			`+` {
				tokens << Token{
					kind: .plus
					line: line
				}
			}
			`-` {
				tokens << Token{
					kind: .minus
					line: line
				}
			}
			`*` {
				tokens << Token{
					kind: .star
					line: line
				}
			}
			`/` {
				tokens << Token{
					kind: .slash
					line: line
				}
			}
			`(` {
				tokens << Token{
					kind: .lparen
					line: line
				}
			}
			`)` {
				tokens << Token{
					kind: .rparen
					line: line
				}
			}
			`{` {
				tokens << Token{
					kind: .lbrace
					line: line
				}
			}
			`}` {
				tokens << Token{
					kind: .rbrace
					line: line
				}
			}
			`=` {
				tokens << Token{
					kind: .assign
					line: line
				}
			}
			else {
				return error('unexpected character `${c.ascii_str()}` at line ${line}')
			}
		}
	}

	tokens << Token{
		kind: .eof
		line: l.line
	}
	return tokens
}

fn (mut l Lexer) read_number() !Token {
	start := l.pos
	line := l.line

	for l.pos < l.src.len && is_digit(l.src[l.pos]) {
		l.pos++
	}

	if l.pos < l.src.len && l.src[l.pos] == `.` {
		l.pos++
		if l.pos >= l.src.len || !is_digit(l.src[l.pos]) {
			return error('expected a digit after the decimal point at line ${line}')
		}
		for l.pos < l.src.len && is_digit(l.src[l.pos]) {
			l.pos++
		}
	}

	if l.pos < l.src.len && (l.src[l.pos] == `e` || l.src[l.pos] == `E`) {
		l.pos++
		if l.pos < l.src.len && (l.src[l.pos] == `+` || l.src[l.pos] == `-`) {
			l.pos++
		}
		if l.pos >= l.src.len || !is_digit(l.src[l.pos]) {
			return error('expected a digit in the exponent at line ${line}')
		}
		for l.pos < l.src.len && is_digit(l.src[l.pos]) {
			l.pos++
		}
	}

	text := l.src[start..l.pos].clone()
	return Token{
		kind: .number
		text: text
		num: text.f64()
		line: line
	}
}

fn (mut l Lexer) read_ident() Token {
	start := l.pos
	line := l.line

	for l.pos < l.src.len && is_ident_char(l.src[l.pos]) {
		l.pos++
	}

	text := l.src[start..l.pos].clone()
	kind := if text == 'puts' { TokenKind.puts } else { TokenKind.ident }
	return Token{
		kind: kind
		text: text
		line: line
	}
}

fn is_digit(c u8) bool {
	return c >= `0` && c <= `9`
}

fn is_ident_start(c u8) bool {
	return (c >= `a` && c <= `z`) || (c >= `A` && c <= `Z`) || c == `_`
}

fn is_ident_char(c u8) bool {
	return is_ident_start(c) || is_digit(c)
}
