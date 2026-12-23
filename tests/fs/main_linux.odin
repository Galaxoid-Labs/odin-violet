package main

import "core:fmt"
import fs "../../violet/fs"

root :: "sdkfsprobe.test"
dir :: root+"/nested"
path :: dir+"/file.bin"

check :: proc(name: string, ok: bool) {
	fmt.println("ODCOMPAT", ok ? "PASS" : "FAIL", name)
	if !ok {failures += 1}
	total += 1
}
failures, total: int

same :: proc(name, wanted: string) -> bool {
	bytes, err := fs.read_file(name)
	defer delete(bytes)
	if err != .NONE {fmt.println("ODCOMPAT INFO read", err)}
	return err == .NONE && string(bytes) == wanted
}

test :: proc() {
	present, e := fs.exists(root)
	if present || e != .NONE {fmt.println("ODCOMPAT INFO occupied", present, e); return}
	err := fs.mkdir_all(dir)
	fmt.println("ODCOMPAT INFO mkdir", err)
	check("fs.mkdirs", err == .NONE)
	if err != .NONE {return}
	defer fs.rmdir(root)
	defer fs.rmdir(dir)
	check("fs.mkdirs_again", fs.mkdir_all(dir) == .NONE)
	info, se := fs.stat(dir)
	check("fs.directory", se == .NONE && info.is_dir)
	defer fs.remove(path)
	err = fs.write_file(path, transmute([]byte)string("violet"))
	fmt.println("ODCOMPAT INFO write", err)
	check("fs.publish", err == .NONE && same(path,"violet"))
	err = fs.write_file(path, transmute([]byte)string("new"))
	check("fs.replace", err == .NONE && same(path,"new"))
	check("fs.append", fs.append_file(path, transmute([]byte)string("!")) == .NONE && same(path,"new!"))
	{
		f, fe := fs.open(path, .Update)
		if fe != .NONE {fmt.println("ODCOMPAT INFO update", fe); return}
		defer fs.close(&f)
		pos, pe := fs.seek(f, -1, .End)
		check("fs.seek", pe == .NONE && pos == 3)
		n, we := fs.write_at(f, transmute([]byte)string("N"), 0)
		check("fs.write_at", we == .NONE && n == 1)
		buf: [1]byte
		count, re := fs.read_at(f, buf[:], 0)
		check("fs.read_at", re == .NONE && count == 1 && buf[0] == 'N')
		check("fs.cursor", fs.read_exact(f, buf[:]) == .NONE && buf[0] == '!')
		check("fs.truncate", fs.truncate(f, 2) == .NONE && fs.flush(f) == .NONE)
	}
	check("fs.contents", same(path, "Ne"))
	{
		d, de := fs.open_dir(dir)
		if de != .NONE {fmt.println("ODCOMPAT INFO directory", de); return}
		defer fs.close_dir(&d)
		name, ne := fs.next(d)
		fmt.println("ODCOMPAT INFO entry", name, ne)
		check("fs.entry", ne == .NONE && name == "file.bin")
		end, ee := fs.next(d)
		check("fs.end", ee == .NONE && end == "")
	}
	large := make([]byte, 70000)
	defer delete(large)
	for &v, i in large {v = byte(i%251)}
	err = fs.write_file(path, large)
	fmt.println("ODCOMPAT INFO large", err)
	check("fs.large", err == .NONE && same(path,string(large)))
	backup :: dir+"/backup"
	renamed :: dir+"/renamed"
	check("fs.copy", fs.copy_file(path, backup) == .NONE && same(backup,string(large)))
	check("fs.rename", fs.rename(backup, renamed) == .NONE && same(renamed,string(large)))
	fs.remove(backup)
	fs.remove(renamed)
	_, limit := fs.read_file(path, 1024)
	check("fs.limit", limit == .EFBIG)
	check("fs.empty", fs.write_file(path, nil) == .NONE && same(path,""))
	check("fs.delete", fs.remove(path) == .NONE)
	{
		f, create_err := fs.open(path, .Create)
		check("fs.create", create_err == .NONE && fs.write(f, large[:12]) == .NONE)
		check("fs.close", fs.close(&f) == .NONE && fs.close(&f) == .EBADF)
		check("fs.closed", fs.flush(f) == .EBADF)
		fs.remove(path)
	}
	_, missing := fs.read_file(path)
	check("fs.missing", missing == .ENOENT)
	_, invalid := fs.open(dir+"/../file", .Read)
	check("fs.traversal", invalid == .EINVAL)
	_, absolute := fs.stat("/data/sdkfsprobe")
	check("fs.absolute", absolute == .EINVAL)
	_, embedded := fs.stat(path+"\x00ignored")
	check("fs.nul", embedded == .EINVAL)
	persist()
}

persist :: proc() {
	settings :: dir+"/settings.json"
	journal :: dir+"/session"
	defer fs.remove(settings)
	defer fs.remove(journal+".a")
	defer fs.remove(journal+".b")
	defer fs.remove(settings+".tmp")
	Config :: struct {count: int, muted: bool}
	c := Config{42, true}
	dst: Config
	check("fs.json", fs.save_json(settings, c) == .NONE && fs.load_json(settings, &dst) == .NONE && dst == c)
	// An existing sibling belongs to its creator. Refuse to overwrite it.
	check("fs.collision", fs.append_file(settings+".tmp", transmute([]byte)string("busy")) == .NONE &&
	      fs.write_file(settings,nil) == .EEXIST && same(settings+".tmp","busy") && fs.load_json(settings,&dst) == .NONE)
	fs.remove(settings+".tmp")
	check("fs.invalid_json", fs.write_file(settings, transmute([]byte)string("{")) == .NONE &&
	      fs.load_json(settings, &dst) == .EINVAL)
	buf: [32]byte
	_, _, absent := fs.load_snapshot(journal, buf[:])
	check("fs.no_save", absent == .ENOENT)
	first := transmute([]byte)string("first")
	second := transmute([]byte)string("second")
	check("fs.save1", fs.save_snapshot(journal,first) == .NONE)
	check("fs.save2", fs.save_snapshot(journal,second) == .NONE)
	data, seq, err := fs.load_snapshot(journal,buf[:])
	check("fs.latest", err == .NONE && seq == 2 && string(data) == "second")
	_, _, short := fs.load_snapshot(journal,buf[:1])
	check("fs.buffer", short == .ENOBUFS)
	stats, ue := fs.usage(root)
	fmt.println("ODCOMPAT INFO usage", stats, ue)
	check("fs.usage", ue == .NONE && stats.files == 3 && stats.directories == 2 && stats.bytes == 44)
	check("fs.corrupt", fs.append_file(journal+".b",first) == .NONE)
	data, seq, err = fs.load_snapshot(journal,buf[:])
	check("fs.recover", err == .NONE && seq == 1 && string(data) == "first")
	check("fs.repair", fs.save_snapshot(journal,second) == .NONE)
	data, seq, err = fs.load_snapshot(journal,buf[:])
	check("fs.repaired", err == .NONE && seq == 2 && string(data) == "second")
	check("fs.torn", fs.write_file(journal+".b",nil) == .NONE)
	data, seq, err = fs.load_snapshot(journal,buf[:])
	check("fs.fallback", err == .NONE && seq == 1 && string(data) == "first")
	check("fs.both_bad", fs.write_file(journal+".a",nil) == .NONE && fs.save_snapshot(journal,first) == .EIO)
}

main :: proc() {
	fmt.println("ODCOMPAT BEGIN")
	test()
	sql_tests()
	fmt.println("ODCOMPAT END", total-failures, failures)
}
