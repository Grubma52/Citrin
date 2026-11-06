module main

enum TokenKind {
	eof
	number
	string_lit
	symbol
	boolean
	null_lit
	def
	ident
	colon
	comma
	pipe
	dotdot
	dollar
	tilde
	plus
	minus
	star
	slash
	bang
	eq_eq
	bang_eq
	lt
	gt
	lt_eq
	gt_eq
	and_and
	or_or
	lparen
	rparen
	lbrace
	rbrace
	lbracket
	rbracket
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
		if c == `"` || c == `'` {
			tokens << l.read_string(c)!
			continue
		}
		if c == `:` {
			if l.pos + 1 < l.src.len && is_ident_start(l.src[l.pos + 1]) {
				tokens << l.read_symbol()!
			} else {
				tokens << Token{
					kind: .colon
					line: l.line
				}
				l.pos++
			}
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
			`[` {
				tokens << Token{
					kind: .lbracket
					line: line
				}
			}
			`]` {
				tokens << Token{
					kind: .rbracket
					line: line
				}
			}
			`=` {
				if l.pos < l.src.len && l.src[l.pos] == `=` {
					l.pos++
					tokens << Token{
						kind: .eq_eq
						line: line
					}
				} else {
					tokens << Token{
						kind: .assign
						line: line
					}
				}
			}
			`!` {
				if l.pos < l.src.len && l.src[l.pos] == `=` {
					l.pos++
					tokens << Token{
						kind: .bang_eq
						line: line
					}
				} else {
					tokens << Token{
						kind: .bang
						line: line
					}
				}
			}
			`<` {
				if l.pos < l.src.len && l.src[l.pos] == `=` {
					l.pos++
					tokens << Token{
						kind: .lt_eq
						line: line
					}
				} else {
					tokens << Token{
						kind: .lt
						line: line
					}
				}
			}
			`>` {
				if l.pos < l.src.len && l.src[l.pos] == `=` {
					l.pos++
					tokens << Token{
						kind: .gt_eq
						line: line
					}
				} else {
					tokens << Token{
						kind: .gt
						line: line
					}
				}
			}
			`&` {
				if l.pos < l.src.len && l.src[l.pos] == `&` {
					l.pos++
					tokens << Token{
						kind: .and_and
						line: line
					}
				} else {
					return error('unexpected character `&` at line ${line}')
				}
			}
			`|` {
				if l.pos < l.src.len && l.src[l.pos] == `|` {
					l.pos++
					tokens << Token{
						kind: .or_or
						line: line
					}
				} else {
					tokens << Token{
						kind: .pipe
						line: line
					}
				}
			}
			`,` {
				tokens << Token{
					kind: .comma
					line: line
				}
			}
			`$` {
				tokens << Token{
					kind: .dollar
					line: line
				}
			}
			`~` {
				tokens << Token{
					kind: .tilde
					line: line
				}
			}
			`.` {
				if l.pos < l.src.len && l.src[l.pos] == `.` {
					l.pos++
					tokens << Token{
						kind: .dotdot
						line: line
					}
				} else {
					return error('unexpected character `.` at line ${line}')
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
	kind := match text {
		'true', 'false' { TokenKind.boolean }
		'null' { TokenKind.null_lit }
		'def' { TokenKind.def }
		else { TokenKind.ident }
	}
	return Token{
		kind: kind
		text: text
		line: line
	}
}

fn (mut l Lexer) read_symbol() !Token {
	line := l.line
	l.pos++

	if l.pos >= l.src.len || !is_ident_start(l.src[l.pos]) {
		return error('expected a symbol name after `:` at line ${line}')
	}

	start := l.pos
	for l.pos < l.src.len && is_ident_char(l.src[l.pos]) {
		l.pos++
	}

	return Token{
		kind: .symbol
		text: l.src[start..l.pos].clone()
		line: line
	}
}

fn (mut l Lexer) read_string(quote u8) !Token {
	line := l.line
	l.pos++
	mut text := []u8{}

	for l.pos < l.src.len {
		c := l.src[l.pos]
		if c == quote {
			l.pos++
			return Token{
				kind: .string_lit
				text: text.bytestr()
				line: line
			}
		}
		if c == `\n` {
			return error('unterminated string at line ${line}')
		}
		if c == `\\` {
			l.pos++
			if l.pos >= l.src.len {
				return error('unterminated string at line ${line}')
			}
			escaped := l.src[l.pos]
			match escaped {
				`n` {
					text << `\n`
				}
				`t` {
					text << `\t`
				}
				`r` {
					text << `\r`
				}
				`\\`, `"`, `'` {
					text << escaped
				}
				else {
					return error('unknown escape sequence `\\${escaped.ascii_str()}` at line ${line}')
				}
			}
			l.pos++
			continue
		}
		text << c
		l.pos++
	}

	return error('unterminated string at line ${line}')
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
