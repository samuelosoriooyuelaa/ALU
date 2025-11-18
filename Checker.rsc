module Checker

import AST;
import Parser;
import IO;
import Set;
import Map;
import List;
import String;

// Simple type checking without TypePal for now
// We'll implement a basic type checker that verifies:
// 1. Variables are declared before use
// 2. Types match in operations
// 3. Function parameters match their usage

data CheckResult = checkResult(bool success, list[str] errors, list[str] warnings);

// Type environment
alias TypeEnv = map[str, AluType];

// Main checking function
CheckResult checkProgram(loc file) {
    try {
        AST::Module ast = parseModuleToAST(file);
        return checkModule(ast);
    } catch ParseError(loc l): {
        return checkResult(false, ["Parse error at <l>"], []);
    } catch value e: {
        return checkResult(false, ["Error: <e>"], []);
    }
}

CheckResult checkModule(AST::Module m) {
    list[str] errors = [];
    list[str] warnings = [];
    TypeEnv env = ();
    
    // Collect module-level variables
    for (v <- m.vars) {
        <env, errs, warns> = addVariable(v, env);
        errors += errs;
        warnings += warns;
    }
    
    // Collect all function and data declarations
    for (e <- m.elements) {
        switch(e) {
            case functionElement(Function f): {
                <env, errs, warns> = checkFunction(f, env);
                errors += errs;
                warnings += warns;
            }
            case dataElement(Data d): {
                <env, errs, warns> = checkData(d, env);
                errors += errs;
                warnings += warns;
            }
        }
    }
    
    return checkResult(isEmpty(errors), errors, warnings);
}

tuple[TypeEnv, list[str], list[str]] addVariable(TypedVar v, TypeEnv env) {
    switch(v) {
        case typedVar(str id, AluType t): {
            if (id in env) {
                return <env, ["Variable <id> already declared"], []>;
            }
            return <env + (id: t), [], []>;
        }
        case untypedVar(str id): {
            if (id in env) {
                return <env, ["Variable <id> already declared"], []>;
            }
            return <env + (id: voidType()), [], ["Variable <id> has no type annotation"]>;
        }
    }
}

tuple[TypeEnv, list[str], list[str]] checkFunction(Function f, TypeEnv globalEnv) {
    list[str] errors = [];
    list[str] warnings = [];
    TypeEnv localEnv = globalEnv;
    
    // Add function to environment
    list[AluType] paramTypes = [getVarType(p) | p <- f.params];
    AluType returnType = voidType(); // Simplified - could be inferred
    localEnv[f.name] = functionType(paramTypes, returnType);
    
    // Check assignments
    for (a <- f.assign) {
        <localEnv, errs, warns> = checkAssignment(a, localEnv);
        errors += errs;
        warnings += warns;
    }
    
    // Add parameters to local environment
    for (p <- f.params) {
        <localEnv, errs, warns> = addVariable(p, localEnv);
        errors += errs;
        warnings += warns;
    }
    
    // Check body
    <localEnv, errs, warns> = checkBody(f.body, localEnv);
    errors += errs;
    warnings += warns;
    
    return <globalEnv + (f.name: functionType(paramTypes, returnType)), errors, warnings>;
}

tuple[TypeEnv, list[str], list[str]] checkData(Data d, TypeEnv env) {
    list[str] errors = [];
    list[str] warnings = [];
    
    // Add data type to environment
    env[d.name] = customType(d.name);
    
    // Check assignments
    for (a <- d.assign) {
        <env, errs, warns> = checkAssignment(a, env);
        errors += errs;
        warnings += warns;
    }
    
    // Create environment with data fields
    TypeEnv dataEnv = env;
    for (v <- d.vars) {
        <dataEnv, errs, warns> = addVariable(v, dataEnv);
        errors += errs;
        warnings += warns;
    }
    
    // Check data body
    switch(d.dataBody) {
        case constructorBody(Constructor cons): {
            if (cons.id != d.name) {
                errors += ["Constructor name <cons.id> does not match data name <d.name>"];
            }
            // Constructor fields will be checked by StructureValidator
        }
        case functionBody(Function f): {
            <dataEnv, errs, warns> = checkFunction(f, dataEnv);
            errors += errs;
            warnings += warns;
        }
    }
    
    return <env, errors, warnings>;
}

tuple[TypeEnv, list[str], list[str]] checkAssignment(Assignment a, TypeEnv env) {
    switch(a) {
        case assignment(str id, AluType t): {
            if (id in env) {
                return <env, ["Variable <id> already declared"], []>;
            }
            return <env + (id: t), [], []>;
        }
        case assignmentNoType(str id): {
            if (id in env) {
                return <env, ["Variable <id> already declared"], []>;
            }
            return <env + (id: voidType()), [], ["Assignment to <id> has no type annotation"]>;
        }
    }
}

tuple[TypeEnv, list[str], list[str]] checkBody(Body b, TypeEnv env) {
    list[str] errors = [];
    list[str] warnings = [];
    
    for (s <- b.statements) {
        <env, errs, warns> = checkStatement(s, env);
        errors += errs;
        warnings += warns;
    }
    
    return <env, errors, warnings>;
}

tuple[TypeEnv, list[str], list[str]] checkStatement(Statement s, TypeEnv env) {
    list[str] errors = [];
    list[str] warnings = [];
    TypeEnv resultEnv = env;
    
    switch(s) {
        case expressionStmt(Expression expr): {
            <t, errs> = checkExpression(expr, env);
            errors += errs;
        }
        case variablesStmt(list[TypedVar] vars): {
            for (v <- vars) {
                <resultEnv, errs, warns> = addVariable(v, resultEnv);
                errors += errs;
                warnings += warns;
            }
        }
        case rangeStmt(Range r): {
            <resultEnv, errs, warns> = checkRange(r, resultEnv);
            errors += errs;
            warnings += warns;
        }
        case loopStmt(Loop l): {
            <resultEnv, errs, warns> = checkLoop(l, resultEnv);
            errors += errs;
            warnings += warns;
        }
        case ifStmt(Expression cond, Body thenBody, Body elseBody): {
            <condType, errs> = checkExpression(cond, env);
            errors += errs;
            if (condType != boolType() && condType != voidType()) {
                errors += ["If condition must be Bool, found <prettyType(condType)>"];
            }
            <tmpEnv1, errs1, warns1> = checkBody(thenBody, env);
            <tmpEnv2, errs2, warns2> = checkBody(elseBody, env);
            errors += errs1 + errs2;
            warnings += warns1 + warns2;
        }
        case condStmt(Expression expr, list[Pattern] patterns): {
            <exprType, errs> = checkExpression(expr, env);
            errors += errs;
            for (p <- patterns) {
                <condType, errs1> = checkExpression(p.condition, env);
                <resType, errs2> = checkExpression(p.result, env);
                errors += errs1 + errs2;
            }
        }
        case invocationStmt(Invocation inv): {
            <t, errs> = checkInvocation(inv, env);
            errors += errs;
        }
    }
    
    return <resultEnv, errors, warnings>;
}

tuple[TypeEnv, list[str], list[str]] checkRange(Range r, TypeEnv env) {
    list[str] errors = [];
    list[str] warnings = [];
    
    for (a <- r.assign) {
        <env, errs, warns> = checkAssignment(a, env);
        errors += errs;
        warnings += warns;
    }
    
    <fromType, errs1> = checkPrincipal(r.from, env);
    <toType, errs2> = checkPrincipal(r.to, env);
    errors += errs1 + errs2;
    
    if (fromType != intType() && fromType != voidType()) {
        errors += ["Range start must be Int, found <prettyType(fromType)>"];
    }
    if (toType != intType() && toType != voidType()) {
        errors += ["Range end must be Int, found <prettyType(toType)>"];
    }
    
    return <env, errors, warnings>;
}

tuple[TypeEnv, list[str], list[str]] checkLoop(Loop l, TypeEnv env) {
    list[str] errors = [];
    list[str] warnings = [];
    
    // Add loop variable
    TypeEnv loopEnv = env + (l.id: intType());
    
    <fromType, errs1> = checkPrincipal(l.from, env);
    <toType, errs2> = checkPrincipal(l.to, env);
    errors += errs1 + errs2;
    
    if (fromType != intType() && fromType != voidType()) {
        errors += ["Loop start must be Int, found <prettyType(fromType)>"];
    }
    if (toType != intType() && toType != voidType()) {
        errors += ["Loop end must be Int, found <prettyType(toType)>"];
    }
    
    <loopEnv, errs, warns> = checkBody(l.body, loopEnv);
    errors += errs;
    warnings += warns;
    
    return <env, errors, warnings>;
}

tuple[AluType, list[str]] checkExpression(Expression e, TypeEnv env) {
    list[str] errors = [];
    
    switch(e) {
        case principal(Principal p): return checkPrincipal(p, env);
        case invocation(Invocation inv): return checkInvocation(inv, env);
        case aluBracket(Expression expr): return checkExpression(expr, env);
        case squareBracket(Expression expr): {
            <t, errs> = checkExpression(expr, env);
            return <sequenceType(t), errs>;
        }
        case negation(Expression expr): {
            <t, errs> = checkExpression(expr, env);
            if (t != intType() && t != floatType() && t != voidType()) {
                errs += ["Negation requires Int or Float, found <prettyType(t)>"];
            }
            return <t, errs>;
        }
        case power(Expression lhs, Expression rhs): return checkBinaryArithmetic(lhs, rhs, "**", env);
        case multiplication(Expression lhs, Expression rhs): return checkBinaryArithmetic(lhs, rhs, "*", env);
        case division(Expression lhs, Expression rhs): return checkBinaryArithmetic(lhs, rhs, "/", env);
        case modulo(Expression lhs, Expression rhs): return checkBinaryArithmetic(lhs, rhs, "%", env);
        case addition(Expression lhs, Expression rhs): return checkBinaryArithmetic(lhs, rhs, "+", env);
        case subtraction(Expression lhs, Expression rhs): return checkBinaryArithmetic(lhs, rhs, "-", env);
        case lessThan(Expression lhs, Expression rhs): return checkComparison(lhs, rhs, "\<", env);
        case greaterThan(Expression lhs, Expression rhs): return checkComparison(lhs, rhs, "\>", env);
        case lessOrEqual(Expression lhs, Expression rhs): return checkComparison(lhs, rhs, "\<=", env);
        case greaterOrEqual(Expression lhs, Expression rhs): return checkComparison(lhs, rhs, "\>=", env);
        case notEqual(Expression lhs, Expression rhs): return checkComparison(lhs, rhs, "\<\>", env);
        case equal(Expression lhs, Expression rhs): return checkComparison(lhs, rhs, "=", env);
        case and(Expression lhs, Expression rhs): return checkLogical(lhs, rhs, "and", env);
        case or(Expression lhs, Expression rhs): return checkLogical(lhs, rhs, "or", env);
        case colon(Expression lhs, Expression rhs): {
            <t1, errs1> = checkExpression(lhs, env);
            <t2, errs2> = checkExpression(rhs, env);
            return <tupleType(t1, t2), errs1 + errs2>;
        }
        default: return <voidType(), []>;
    }
}

tuple[AluType, list[str]] checkBinaryArithmetic(Expression lhs, Expression rhs, str op, TypeEnv env) {
    <lhsType, errs1> = checkExpression(lhs, env);
    <rhsType, errs2> = checkExpression(rhs, env);
    list[str] errors = errs1 + errs2;
    
    if ((lhsType == intType() || lhsType == floatType() || lhsType == voidType()) &&
        (rhsType == intType() || rhsType == floatType() || rhsType == voidType())) {
        if (lhsType == floatType() || rhsType == floatType()) {
            return <floatType(), errors>;
        }
        return <intType(), errors>;
    }
    
    errors += ["Operator <op> requires numeric types, found <prettyType(lhsType)> and <prettyType(rhsType)>"];
    return <voidType(), errors>;
}

tuple[AluType, list[str]] checkComparison(Expression lhs, Expression rhs, str op, TypeEnv env) {
    <lhsType, errs1> = checkExpression(lhs, env);
    <rhsType, errs2> = checkExpression(rhs, env);
    list[str] errors = errs1 + errs2;
    
    if ((lhsType == intType() || lhsType == floatType() || lhsType == voidType()) &&
        (rhsType == intType() || rhsType == floatType() || rhsType == voidType())) {
        return <boolType(), errors>;
    }
    
    errors += ["Comparison <op> requires numeric types, found <prettyType(lhsType)> and <prettyType(rhsType)>"];
    return <boolType(), errors>;
}

tuple[AluType, list[str]] checkLogical(Expression lhs, Expression rhs, str op, TypeEnv env) {
    <lhsType, errs1> = checkExpression(lhs, env);
    <rhsType, errs2> = checkExpression(rhs, env);
    list[str] errors = errs1 + errs2;
    
    if (lhsType != boolType() && lhsType != voidType()) {
        errors += ["Logical <op> requires Bool on left, found <prettyType(lhsType)>"];
    }
    if (rhsType != boolType() && rhsType != voidType()) {
        errors += ["Logical <op> requires Bool on right, found <prettyType(rhsType)>"];
    }
    
    return <boolType(), errors>;
}

tuple[AluType, list[str]] checkPrincipal(Principal p, TypeEnv env) {
    switch(p) {
        case boolTrue(): return <boolType(), []>;
        case boolFalse(): return <boolType(), []>;
        case charLit(str _): return <charType(), []>;
        case intLit(int _): return <intType(), []>;
        case floatLit(real _): return <floatType(), []>;
        case identifier(str id): {
            if (id in env) {
                return <env[id], []>;
            }
            return <voidType(), ["Undefined variable: <id>"]>;
        }
    }
}

tuple[AluType, list[str]] checkInvocation(Invocation inv, TypeEnv env) {
    switch(inv) {
        case dollarInvoke(str id, list[str] args): {
            if (id notin env) {
                return <voidType(), ["Undefined function: <id>"]>;
            }
            // Check arguments exist
            list[str] errors = [];
            for (arg <- args) {
                if (arg notin env) {
                    errors += ["Undefined variable: <arg>"];
                }
            }
            return <voidType(), errors>;
        }
        case dotInvoke(str object, str method, list[str] args): {
            if (object notin env) {
                return <voidType(), ["Undefined object: <object>"]>;
            }
            list[str] errors = [];
            for (arg <- args) {
                if (arg notin env) {
                    errors += ["Undefined variable: <arg>"];
                }
            }
            return <voidType(), errors>;
        }
    }
}

// Helper functions
AluType getVarType(typedVar(str _, AluType t)) = t;
AluType getVarType(untypedVar(str _)) = voidType();

str prettyType(intType()) = "Int";
str prettyType(floatType()) = "Float";
str prettyType(boolType()) = "Bool";
str prettyType(charType()) = "Char";
str prettyType(stringType()) = "String";
str prettyType(voidType()) = "Void";
str prettyType(customType(str name)) = name;
str prettyType(functionType(list[AluType] params, AluType ret)) 
    = "(<intercalate(", ", [prettyType(p) | p <- params])>) -\> <prettyType(ret)>";
str prettyType(sequenceType(AluType elem)) = "[<prettyType(elem)>]";
str prettyType(tupleType(AluType first, AluType second)) 
    = "(<prettyType(first)>, <prettyType(second)>)";

// Pretty print results
void printCheckResult(CheckResult result) {
    if (result.success) {
        println("✓ Type checking passed!");
        if (!isEmpty(result.warnings)) {
            println("\nWarnings:");
            for (w <- result.warnings) {
                println("  ⚠ <w>");
            }
        }
    } else {
        println("✗ Type checking failed!");
        println("\nErrors:");
        for (e <- result.errors) {
            println("  ✗ <e>");
        }
        if (!isEmpty(result.warnings)) {
            println("\nWarnings:");
            for (w <- result.warnings) {
                println("  ⚠ <w>");
            }
        }
    }
}