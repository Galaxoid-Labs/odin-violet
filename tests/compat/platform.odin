package main

import "core:fmt"
import "core:os"
import "core:sys/linux"
import "core:net"
import p "core:sys/posix"
import raw "../../violet/raw"
import v "../../violet"
import vn "../../violet/net"

files :: proc() {
	// The compatibility app owns these scratch paths. Never replace an existing file.
	path :: "/data/sdkcompat.tmp"
	next :: "/data/sdkcompat.new"
	dir :: "/data/sdkcompat.dir"
	if os.exists(path) || os.exists(next) || os.exists(dir) {
		fmt.println("ODCOMPAT INFO scratch paths occupied")
		check("os.scratch", false)
		return
	}
	created := os.write_entire_file(path, "violet") == nil
	check("os.write", created)
	defer if os.exists(path) {p.unlink(path)}
	check("os.exists", os.exists(path))
	info, stat_err := os.stat(path, context.temp_allocator)
	if stat_err != nil {fmt.println("ODCOMPAT INFO stat", stat_err)}
	check("os.stat", stat_err == nil && info.size == 6)
	read, re := os.read_entire_file(path, context.allocator)
	defer delete(read)
	check("os.read", re == nil && string(read) == "violet")
	f, fe := os.open(path, {.Read, .Write})
	check("os.open", fe == nil)
	if fe != nil {fmt.println("ODCOMPAT INFO open",fe)}
	if fe == nil {
		defer os.close(f)
		data := [2]byte{65, 66}
		n, we := os.write_at(f, data[:], 2)
		check("os.write_at", n == 2 && we == nil)
		out: [2]byte
		m, e := os.read_at(f, out[:], 2)
		check("os.read_at", m == 2 && e == nil && out == data)
		pos, se := os.seek(f, 2, .Start)
		check("os.seek", se == nil && pos == 2)
		check("os.truncate", os.truncate(f, 3) == nil)
		check("os.flush", os.flush(f) == nil)
	}
	if os.exists(path) {
		renamed := os.rename(path, next) == nil
		check("os.rename", renamed && os.exists(next))
		if renamed {
			check("os.remove", os.remove(next) == nil && !os.exists(next))
			if os.exists(next) {p.unlink(next)}
		}
	}
	made := os.make_directory(dir) == nil
	check("os.mkdir", made)
	if made {
		files, err := os.read_all_directory_by_path(dir, context.allocator)
		check("os.list", err == nil && len(files) == 0)
		if err == nil {os.file_info_slice_delete(files, context.allocator)}
		d := p.opendir(dir)
		check("posix.opendir", d != nil)
		if d != nil {p.closedir(d)}
		check("os.rmdir", os.remove(dir) == nil)
	}
	for size in ([3]int{4096, 16384, 70000}) {
		defer free_all(context.temp_allocator)
		b := make([]byte, size)
		defer delete(b)
		for &v, i in b {v = byte(i%251)}
		err := os.write_entire_file(path, b)
		back, e := os.read_entire_file(path, context.allocator)
		defer delete(back)
		check(fmt.tprintf("os.bytes_%d", size), err == nil && e == nil && string(back) == string(b))
		if err != nil || e != nil {fmt.println("ODCOMPAT INFO file",size,err,e,len(back))}
		os.remove(path)
	}
}

network :: proc() {
	_, err := net.resolve_ip4("example.com:80")
	check("net.default_dns", err == nil)
	_, e := vn.resolve("example.com", 80)
	check("net.system_dns", e == nil)
	d: [2]p.FD
	if p.pipe(&d) != .OK {check("posix.pipe",false);return}
	defer p.close(d[0])
	defer p.close(d[1])
	b: u8 = 73
	written := p.write(d[1], &b, 1)
	ok, pe := v.wait_readable(d[0], 500)
	check("posix.poll", ok && pe == .NONE)
	if ok {
		c: u8
		check("posix.pipe", written == 1 && p.read(d[0], &c, 1) == 1 && c == 73)
	}
}
// Use independent paths and direct descriptors to distinguish kernel behavior
// from core:os metadata and /proc lookups.
posix_files :: proc() {
	path :: "/data/sdkcompat.io"
	next :: "/data/sdkcompat.mv"
	if os.exists(next) {check("posix.scratch", false); return}
	fd := p.open(path, {.CREAT, .EXCL, .RDWR}, {.IRUSR, .IWUSR})
	check("posix.open", fd >= 0)
	if fd < 0 {return}
	defer p.unlink(path)
	{
		defer p.close(fd)
		link := fmt.ctprintf("/proc/self/fd/%d", fd)
		name: [256]byte
		sx: linux.Statx
		check("linux.statx", linux.statx(linux.Fd(fd), "", {.EMPTY_PATH}, {.SIZE}, &sx) == .NONE)
		check("proc.fd_link", p.readlink(link, raw_data(name[:]), 256) > 0)
		for size in ([4]int{4096, 16384, 65536, 70000}) {
			buf := make([]byte, size)
			defer delete(buf)
			for &v, i in buf {v = byte(i%251)}
			out := make([]byte, size)
			defer delete(out)
			_ = p.lseek(fd, 0, .SET)
			we := raw.write_all(fd, buf)
			_ = p.lseek(fd, 0, .SET)
			re := raw.read_exact(fd, out)
			check(fmt.tprintf("posix.bytes_%d", size), we == .NONE && re == .NONE && string(buf) == string(out))
			if we != .NONE || re != .NONE {fmt.println("ODCOMPAT INFO io", size, we, re)}
		}
		check("posix.fsync", p.fsync(fd) == .OK)
		probe := p.open(path, {})
		if probe >= 0 {
			defer p.close(probe)
			data := make([]byte, 70000)
			defer delete(data)
			good := raw.read_exact(probe, data) == .NONE
			for b, i in data {
				if b != byte(i%251) {good = false; break}
			}
			check("posix.reopen_70000", good)
		} else {check("posix.reopen_70000", false)}
		check("posix.seek", p.lseek(fd, 17, .SET) == 17)
		data := [2]byte{65, 66}
		check("posix.pwrite", p.pwrite(fd, raw_data(data[:]), 2, 8) == 2)
		out: [2]byte
		check("posix.pread", p.pread(fd, raw_data(out[:]), 2, 8) == 2 && out == data)
		check("posix.truncate", p.ftruncate(fd, 31) == .OK)
		st: p.stat_t
		check("posix.fstat", p.fstat(fd, &st) == .OK && st.st_size == 31)
	}
	moved := p.rename(path, next) == 0
	check("posix.rename", moved)
	if moved {
		check("posix.unlink", p.unlink(next) == .OK)
	}
}
