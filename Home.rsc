module Home

import AST;
import Parser;
import Checker;
import StructureValidator;
import IO;

// Complete validation of an ALU program
void validateALU(loc file) {
    println("==================================================");
    println("  ALU Program Validation");
    println("==================================================");
    println("File: <file>\n");
    
    try {
        // Step 1: Parse
        println("[1/3] Parsing...");
        Module ast = parseModuleToAST(file);
        println("✓ Parsing successful\n");
        
        // Step 2: Type checking with TypePal
        println("[2/3] Type checking...");
        <typeSuccess, typeMessages> = checkALUModule(ast);
        
        if (typeSuccess) {
            println("✓ Type checking passed");
        } else {
            println("✗ Type checking failed with <size(typeMessages)> issue(s):");
            for (msg <- typeMessages) {
                println("  <msg>");
            }
        }
        println();
        
        // Step 3: Structure validation
        println("[3/3] Validating data structures...");
        <structSuccess, structErrors> = validateDataStructures(ast);
        
        if (structSuccess) {
            println("✓ All data structures are valid");
        } else {
            println("✗ Structure validation failed with <size(structErrors)> error(s):");
            for (err <- structErrors) {
                println("  <formatValidationError(err)>");
            }
        }
        println();
        
        // Summary
        println("==================================================");
        println("  Validation Summary");
        println("==================================================");
        if (typeSuccess && structSuccess) {
            println("✓✓✓ All checks passed! Program is valid.");
        } else {
            println("✗✗✗ Validation failed:");
            if (!typeSuccess) println("  - Type errors found");
            if (!structSuccess) println("  - Structure errors found");
        }
        println("==================================================");
        
    } catch ParseError(loc l): {
        println("✗ Parse error at <l>");
    } catch e: {
        println("✗ Unexpected error: <e>");
    }
}

// Validate from string
void validateALUString(str input) {
    println("==================================================");
    println("  ALU Program Validation (from string)");
    println("==================================================\n");
    
    try {
        // Step 1: Parse
        println("[1/3] Parsing...");
        Module ast = parseModuleToAST(input);
        println("✓ Parsing successful\n");
        
        // Step 2: Type checking
        println("[2/3] Type checking...");
        <typeSuccess, typeMessages> = checkALUModule(ast);
        
        if (typeSuccess) {
            println("✓ Type checking passed");
        } else {
            println("✗ Type checking failed:");
            for (msg <- typeMessages) {
                println("  <msg>");
            }
        }
        println();
        
        // Step 3: Structure validation
        println("[3/3] Validating data structures...");
        <structSuccess, structErrors> = validateDataStructures(ast);
        
        if (structSuccess) {
            println("✓ All data structures are valid");
        } else {
            println("✗ Structure validation failed:");
            for (err <- structErrors) {
                println("  <formatValidationError(err)>");
            }
        }
        println();
        
        // Summary
        println("==================================================");
        if (typeSuccess && structSuccess) {
            println("✓✓✓ All checks passed!");
        } else {
            println("✗✗✗ Validation failed");
        }
        println("==================================================");
        
    } catch ParseError(loc l): {
        println("✗ Parse error at <l>");
    } catch e: {
        println("✗ Unexpected error: <e>");
    }
}

// Example usage with typed variables
void testTypedExample() {
    str program = "
        'x: Int, y: Int, z: Float
        '
        'add = function (a: Int, b: Int) do
        '  a + b
        'end add
        '
        'point = data with x: Int, y: Int
        '  point = struct (x: Int, y: Int)
        'end point
    ";
    
    validateALUString(program);
}