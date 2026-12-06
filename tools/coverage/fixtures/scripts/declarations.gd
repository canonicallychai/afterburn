extends RefCounted

const FALSE_DECLARATIONS = """
func from_double_string(): pass
# The other quote style inside this string is not a delimiter: '''
"""
const MORE_FALSE_DECLARATIONS = '''
static func from_single_string(): pass
'''
# func from_comment(): pass
const RAW_QUOTES = r"\"\"\"" # The raw string contains escaped quotes.
const HASH = "a # func from_string(): pass"

@warning_ignore("unused_parameter")
static func signature(
    unused: Array[Dictionary] = [{"colon: ) ] #": [1, 2]}], # )
    suffix: String = ":) #"
) -> Array[String]: # Closing line is not the original declaration location.
    # Leading body comments must stay within the function.
    return [suffix]

func inline_body() -> int: var result := 2; return result # Keep both statements.
func multiline_inline(
    extra := 3
) -> int: return extra + (
    1
)

var named = func named_lambda() -> int: return 5
var anonymous = func() -> int: return 6
var continued = \
    func continued_lambda() -> int: return 7

@abstract class Contract:
    @abstract func count() -> int
    @abstract
    func also_abstract(
        amount: int
    ) -> int

class Concrete extends Contract:
    @warning_ignore("unused_parameter") func count() -> int: return 8
    func also_abstract(amount: int) -> int: return amount

class Other:
    func count() -> int:
        return 9

func 未実行() -> void:
    pass
