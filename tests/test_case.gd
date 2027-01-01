extends RefCounted
## 所有测试脚本的基类。测试方法名以 test_ 开头，在里面调用 expect_* 做检查。

var checks := 0
var failures: Array[String] = []


func expect_true(condition: bool, message: String = "") -> void:
	checks += 1
	if not condition:
		failures.append("应为真但为假。" + message)


func expect_eq(actual, expected, message: String = "") -> void:
	checks += 1
	if typeof(actual) != typeof(expected) or actual != expected:
		failures.append("期望 %s，实际 %s。%s" % [str(expected), str(actual), message])


func expect_ne(actual, unexpected, message: String = "") -> void:
	checks += 1
	if typeof(actual) == typeof(unexpected) and actual == unexpected:
		failures.append("不应等于 %s。%s" % [str(unexpected), message])
