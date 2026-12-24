#include "omw_compat.h"
#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* Tiny expression evaluator: numbers, + - * / parentheses. Enough for
 * JavaScriptCore smoke tests such as 6*7. */

typedef struct { const char *s; size_t i; } parser;

static void skip(parser *p) { while (p->s[p->i] && isspace((unsigned char)p->s[p->i])) p->i++; }

static int parse_expr(parser *p, double *out);

static int parse_factor(parser *p, double *out) {
    skip(p);
    if (p->s[p->i] == '(') {
        p->i++;
        if (parse_expr(p, out) != 0) return -1;
        skip(p);
        if (p->s[p->i] != ')') return -1;
        p->i++;
        return 0;
    }
    const char *s = p->s + p->i;
    if (!isdigit((unsigned char)*s) && *s != '.') return -1;
    double v = 0;
    int seen = 0;
    while (isdigit((unsigned char)*s)) { v = v * 10 + (*s - '0'); s++; seen = 1; }
    if (*s == '.') {
        double place = 0.1;
        s++;
        while (isdigit((unsigned char)*s)) { v += (*s - '0') * place; place *= 0.1; s++; seen = 1; }
    }
    if (!seen) return -1;
    p->i = (size_t)(s - p->s);
    *out = v;
    return 0;
}

static int parse_term(parser *p, double *out) {
    if (parse_factor(p, out) != 0) return -1;
    for (;;) {
        skip(p);
        char op = p->s[p->i];
        if (op != '*' && op != '/') return 0;
        p->i++;
        double rhs;
        if (parse_factor(p, &rhs) != 0) return -1;
        if (op == '*') *out *= rhs;
        else {
            if (rhs == 0) return -1;
            *out /= rhs;
        }
    }
}

static int parse_expr(parser *p, double *out) {
    if (parse_term(p, out) != 0) return -1;
    for (;;) {
        skip(p);
        char op = p->s[p->i];
        if (op != '+' && op != '-') return 0;
        p->i++;
        double rhs;
        if (parse_term(p, &rhs) != 0) return -1;
        if (op == '+') *out += rhs;
        else *out -= rhs;
    }
}

int omw_js_eval_number(const char *expr, double *out) {
    if (!expr || !out) return -1;
    parser p = {expr, 0};
    if (parse_expr(&p, out) != 0) return -1;
    skip(&p);
    return p.s[p.i] == 0 ? 0 : -1;
}

int omw_js_eval_string(const char *expr, char *out, size_t cap) {
    if (!expr || !out || cap == 0) return -1;
    /* "a"+"b" concatenation, otherwise stringify a numeric expression. */
    if (expr[0] == '"') {
        size_t n = 0;
        const char *p = expr;
        while (*p) {
            if (*p == '"') {
                p++;
                while (*p && *p != '"') {
                    if (n + 1 >= cap) return -1;
                    out[n++] = *p++;
                }
                if (*p == '"') p++;
            } else if (*p == '+' || isspace((unsigned char)*p)) {
                p++;
            } else {
                break;
            }
        }
        if (*p == 0) { out[n] = 0; return 0; }
    }
    double v;
    if (omw_js_eval_number(expr, &v) != 0) return -1;
    snprintf(out, cap, "%g", v);
    return 0;
}
