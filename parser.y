%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern int yylineno;
extern int yylex();
extern FILE *yyin;

void yyerror(const char *s);

typedef struct Symbol {
    char *name;
    char *type;
    struct Symbol *next;
} Symbol;

Symbol *symbolTable = NULL;

FILE *out = NULL;
char generated_filename[256] = "generated.cpp";

/* ---------- Symbol Table Handling ---------- */
void insertSymbol(char *name, char *type) {
    Symbol *sym = (Symbol*)malloc(sizeof(Symbol));
    sym->name = strdup(name);
    sym->type = strdup(type);
    sym->next = symbolTable;
    symbolTable = sym;

    if (out) {
        if (strcmp(type, "integer") == 0)
            fprintf(out, "    int %s = 0;\n", name);
        else
            fprintf(out, "    double %s = 0.0;\n", name);
    }
}

char* lookupSymbol(char *name) {
    Symbol *sym = symbolTable;
    while (sym) {
        if (strcmp(sym->name, name) == 0)
            return sym->type;
        sym = sym->next;
    }
    return NULL;
}

/* ---------- String Utilities ---------- */
char *concat3(const char *a, const char *b, const char *c) {
    size_t la = a ? strlen(a) : 0;
    size_t lb = b ? strlen(b) : 0;
    size_t lc = c ? strlen(c) : 0;
    char *res = (char*)malloc(la + lb + lc + 1);
    res[0] = '\0';
    if (a) strcat(res, a);
    if (b) strcat(res, b);
    if (c) strcat(res, c);
    return res;
}

char *make_copy(const char *s) {
    return s ? strdup(s) : NULL;
}
%}

%union {
    int ival;
    float fval;
    char *sval;
}

%token <sval> IDENTIFIER
%token <ival> INT_LITERAL
%token <fval> FLOAT_LITERAL
%token INTEGER FRACTIONAL IN OUT IF ELSEIF ELSE
%token ASSIGN SEMI LPAREN RPAREN LBRACE RBRACE
%token PLUS MINUS MUL DIV
%token EQ NEQ LEQ GEQ LT GT

%type <sval> declaration assignment io_statement expression

%%

program:
    program statement
    | statement
    ;

statement:
      declaration SEMI
    | assignment SEMI
    | io_statement SEMI
    ;

declaration:
      INTEGER IDENTIFIER {
          if (!lookupSymbol($2)) {
              insertSymbol($2, "integer");
          }
      }
    | FRACTIONAL IDENTIFIER {
          if (!lookupSymbol($2)) {
              insertSymbol($2, "fractional");
          }
      }
    ;

assignment:
      IDENTIFIER ASSIGN expression {
          char *type = lookupSymbol($1);
          if (type && out) {
              fprintf(out, "    %s = %s;\n", $1, $3 ? $3 : "0");
          }
          if ($3) free($3);
      }
    ;

io_statement:
      IN LPAREN IDENTIFIER RPAREN {
          if (lookupSymbol($3) && out)
              fprintf(out, "    std::cin >> %s;\n", $3);
      }
    | OUT LPAREN IDENTIFIER RPAREN {
          if (lookupSymbol($3) && out)
              fprintf(out, "    std::cout << %s << std::endl;\n", $3);
      }
    ;

expression:
      IDENTIFIER { $$ = make_copy($1); }
    | INT_LITERAL {
          char buf[64]; sprintf(buf, "%d", $1);
          $$ = make_copy(buf);
      }
    | FLOAT_LITERAL {
          char buf[64]; sprintf(buf, "%f", $1);
          $$ = make_copy(buf);
      }
    | expression PLUS expression {
          char *res = concat3("(", $1, " + ");
          char *res2 = concat3(res, $3, ")");
          free(res); free($1); free($3);
          $$ = res2;
      }
    | expression MINUS expression {
          char *res = concat3("(", $1, " - ");
          char *res2 = concat3(res, $3, ")");
          free(res); free($1); free($3);
          $$ = res2;
      }
    | expression MUL expression {
          char *res = concat3("(", $1, " * ");
          char *res2 = concat3(res, $3, ")");
          free(res); free($1); free($3);
          $$ = res2;
      }
    | expression DIV expression {
          char *res = concat3("(", $1, " / ");
          char *res2 = concat3(res, $3, ")");
          free(res); free($1); free($3);
          $$ = res2;
      }
    ;

%%

void yyerror(const char *s) {
    fprintf(stderr, "Syntax error: %s at line %d\n", s, yylineno);
}

int main(int argc, char *argv[]) {
    if (argc < 2) {
        fprintf(stderr, "Usage: %s <sourcefile>\n", argv[0]);
        return 1;
    }

    FILE *fp = fopen(argv[1], "r");
    if (!fp) {
        perror("Could not open source file");
        return 1;
    }
    yyin = fp;

    /* Prepare output C++ file */
    out = fopen(generated_filename, "w");
    if (!out) {
        perror("Could not open generated.cpp for writing");
        fclose(fp);
        return 1;
    }

    fprintf(out, "#include <iostream>\n");
    fprintf(out, "#include <string>\n");
    fprintf(out, "int main() {\n");

    yyparse();

    fprintf(out, "    return 0;\n");
    fprintf(out, "}\n");
    fclose(out);
    fclose(fp);

    /* Compile generated C++ file automatically */
    system("g++ -std=c++17 generated.cpp -o generated_executable 2> compile_errors.txt");

    return 0;
}
