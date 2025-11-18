module Parser

import Syntax;
import AST;
import ParseTree;
import Implode;
import IO;

// Parse from file
public start[Module] parseModule(loc file) {
    return parse(#start[Module], file);
}

// Parse from string with source location
public start[Module] parseModule(str input, loc source) {
    return parse(#start[Module], input, source);
}

// Parse from string
public start[Module] parseModule(str input) {
    return parse(#start[Module], input);
}

// Parse and convert to AST from file
public AST::Module parseModuleToAST(loc file) {
    start[Module] cst = parseModule(file);
    return implode(#AST::Module, cst);
}

// Parse and convert to AST from string with source
public AST::Module parseModuleToAST(str input, loc source) {
    start[Module] cst = parseModule(input, source);
    return implode(#AST::Module, cst);
}

// Parse and convert to AST from string
public AST::Module parseModuleToAST(str input) {
    start[Module] cst = parseModule(input);
    return implode(#AST::Module, cst);
}

// Test parsing from file
public void testParse(loc file) {
    println("Parsing file: <file>");
    try {
        start[Module] cst = parseModule(file);
        println("✓ Concrete syntax tree created successfully!");
        
        AST::Module ast = implode(#AST::Module, cst);
        println("✓ Abstract syntax tree created successfully!");
        println("\nAST:");
        println(ast);
    } catch ParseError(loc l): {
        println("✗ Parse error at <l>");
    } catch value e: {
        println("✗ Error: <e>");
    }
}

// Test parsing from string
public void testParseString(str input) {
    println("Parsing input...");
    try {
        start[Module] cst = parseModule(input);
        println("✓ Concrete syntax tree created successfully!");
        
        AST::Module ast = implode(#AST::Module, cst);
        println("✓ Abstract syntax tree created successfully!");
        println("\nAST:");
        println(ast);
    } catch ParseError(loc l): {
        println("✗ Parse error at <l>");
    } catch value e: {
        println("✗ Error: <e>");
    }
}