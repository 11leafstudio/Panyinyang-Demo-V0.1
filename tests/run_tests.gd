extends SceneTree
## 自动测试入口。CI 用 Godot 无界面模式运行：
##   godot --headless --path . --script res://tests/run_tests.gd
##
## 会依次运行 tests/unit 和 tests/replay 下所有 test_*.gd 文件里的 test_* 方法。
## 最后一行固定输出 YY_TESTS_RESULT，供 tools/run_godot_tests.sh 判断结果。
## 一个检查都没做的测试方法视为失败，防止“什么都没测却显示通过”。

const TEST_DIRS := ["res://tests/unit", "res://tests/replay"]


func _initialize() -> void:
	var files := 0
	var tests := 0
	var checks := 0
	var problems: Array[String] = []

	for dir_path in TEST_DIRS:
		for file_name in _test_files(dir_path):
			var path: String = dir_path + "/" + file_name
			var script = load(path)
			if script == null or not script.can_instantiate():
				problems.append("%s：脚本无法加载" % path)
				continue
			files += 1
			var seen := {}
			for method in script.get_script_method_list():
				var method_name: String = method["name"]
				if not method_name.begins_with("test_") or seen.has(method_name):
					continue
				seen[method_name] = true
				tests += 1
				var case = script.new()
				case.call(method_name)
				checks += case.checks
				if case.checks == 0:
					problems.append("%s::%s：没有做任何检查" % [path, method_name])
				for failure in case.failures:
					problems.append("%s::%s：%s" % [path, method_name, failure])
				print("  %s %s::%s" % ["✗" if case.failures.size() > 0 or case.checks == 0 else "✓", file_name, method_name])

	if tests == 0:
		problems.append("一个测试都没找到")

	for p in problems:
		printerr("失败 → " + p)
	print("YY_TESTS_RESULT files=%d tests=%d checks=%d failed=%d" % [files, tests, checks, problems.size()])
	quit(0 if problems.is_empty() else 1)


func _test_files(dir_path: String) -> Array[String]:
	var result: Array[String] = []
	if not DirAccess.dir_exists_absolute(dir_path):
		return result
	for f in DirAccess.get_files_at(dir_path):
		if f.begins_with("test_") and f.ends_with(".gd"):
			result.append(f)
	result.sort()
	return result
