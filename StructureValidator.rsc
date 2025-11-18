module StructureValidator

import AST;
import Parser;
import IO;
import Set;
import List;
import Map;

// Validation errors for Rule 4: verify elements used in data structures exist
data ValidationError 
    = undefinedField(str dataName, str fieldName)
    | fieldTypeMismatch(str dataName, str fieldName, str expected, str found)
    | duplicateField(str dataName, str fieldName)
    | missingField(str dataName, str fieldName)
    ;

data ValidationResult = validationResult(bool success, list[ValidationError] errors, list[str] warnings);

// Main validation function
ValidationResult validateStructures(loc file) {
    try {
        AST::Module ast = parseModuleToAST(file);
        return validateModule(ast);
    } catch ParseError(loc l): {
        println("Parse error at <l>");
        return validationResult(false, [], []);
    } catch value e: {
        println("Error: <e>");
        return validationResult(false, [], []);
    }
}

ValidationResult validateModule(AST::Module m) {
    list[ValidationError] errors = [];
    list[str] warnings = [];
    
    // Build a map of all data declarations
    map[str, Data] dataDecls = ();
    for (e <- m.elements) {
        if (dataElement(Data d) := e) {
            dataDecls[d.name] = d;
        }
    }
    
    // Validate each data structure
    for (dataName <- dataDecls) {
        <errs, warns> = validateData(dataDecls[dataName], dataDecls);
        errors += errs;
        warnings += warns;
    }
    
    return validationResult(isEmpty(errors), errors, warnings);
}

tuple[list[ValidationError], list[str]] validateData(Data d, map[str, Data] allData) {
    list[ValidationError] errors = [];
    list[str] warnings = [];
    
    // Get declared fields from the data definition
    set[str] declaredFields = {getVarId(v) | v <- d.vars};
    map[str, AluType] fieldTypes = (getVarId(v): getVarType(v) | v <- d.vars);
    
    // Check the data body
    if (constructorBody(Constructor cons) := d.dataBody) {
        <errs, warns> = validateConstructor(d.name, cons, declaredFields, fieldTypes, allData);
        errors += errs;
        warnings += warns;
    }
    // Functions in data bodies don't need field validation
    
    return <errors, warnings>;
}

tuple[list[ValidationError], list[str]] validateConstructor(
    str dataName, 
    Constructor cons, 
    set[str] declaredFields, 
    map[str, AluType] fieldTypes,
    map[str, Data] allData
) {
    list[ValidationError] errors = [];
    list[str] warnings = [];
    
    // Get constructor fields
    list[str] consFields = [getVarId(v) | v <- cons.vars];
    
    // Rule 4.1: Check for duplicates in constructor
    set[str] seen = {};
    for (field <- consFields) {
        if (field in seen) {
            errors += [duplicateField(dataName, field)];
        }
        seen += {field};
    }
    
    // Rule 4.2: Check that all constructor fields are declared in the data
    for (v <- cons.vars) {
        str fieldId = getVarId(v);
        if (fieldId notin declaredFields) {
            errors += [undefinedField(dataName, fieldId)];
        } else {
            // Rule 4.3: Check type compatibility if types are specified
            AluType consType = getVarType(v);
            AluType declaredType = fieldTypes[fieldId];
            
            if (consType != voidType() && declaredType != voidType() && 
                !typesCompatible(consType, declaredType)) {
                errors += [fieldTypeMismatch(dataName, fieldId, 
                    prettyType(declaredType), prettyType(consType))];
            }
        }
    }
    
    // Rule 4.4: Check that all declared fields are used in constructor
    set[str] usedFields = toSet(consFields);
    for (field <- declaredFields) {
        if (field notin usedFields) {
            warnings += ["Field \'<field>\' declared in data \'<dataName>\' but not used in constructor"];
        }
    }
    
    return <errors, warnings>;
}

// Helper: check if two types are compatible
bool typesCompatible(AluType t1, AluType t2) {
    if (t1 == t2) return true;
    // Could add more sophisticated compatibility rules here
    // For example: Int compatible with Float in some contexts
    return false;
}

// Helper functions
str getVarId(typedVar(str id, AluType _)) = id;
str getVarId(untypedVar(str id)) = id;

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

// Pretty print validation errors
str formatError(undefinedField(str dataName, str fieldName)) 
    = "Field \'<fieldName>\' used in constructor but not declared in data \'<dataName>\'";

str formatError(fieldTypeMismatch(str dataName, str fieldName, str expected, str found))
    = "Field \'<fieldName>\' in data \'<dataName>\' expects type <expected> but constructor uses <found>";

str formatError(duplicateField(str dataName, str fieldName))
    = "Duplicate field \'<fieldName>\' in constructor for data \'<dataName>\'";

str formatError(missingField(str dataName, str fieldName))
    = "Field \'<fieldName>\' declared in data \'<dataName>\' but not used in constructor";

// Pretty print validation results
void printValidationResult(ValidationResult result) {
    if (result.success) {
        println("✓ Structure validation passed!");
        if (!isEmpty(result.warnings)) {
            println("\nWarnings:");
            for (w <- result.warnings) {
                println("  ⚠ <w>");
            }
        }
    } else {
        println("✗ Structure validation failed!");
        println("\nErrors:");
        for (e <- result.errors) {
            println("  ✗ <formatError(e)>");
        }
        if (!isEmpty(result.warnings)) {
            println("\nWarnings:");
            for (w <- result.warnings) {
                println("  ⚠ <w>");
            }
        }
    }
}