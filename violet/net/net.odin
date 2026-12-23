// Violet-aware DNS and readiness for standard Odin sockets.
package violet_net

import n "core:net"
import "core:strings"
import p "core:sys/posix"

Endpoint :: n.Endpoint
TCP_Socket :: n.TCP_Socket
UDP_Socket :: n.UDP_Socket
Error :: n.Network_Error
close :: n.close
set_blocking :: n.set_blocking
send_tcp :: n.send_tcp
recv_tcp :: n.recv_tcp
send_udp :: n.send_udp
recv_udp :: n.recv_udp
bound_endpoint :: n.bound_endpoint
peer_endpoint :: n.peer_endpoint
shutdown :: n.shutdown
accept_tcp :: n.accept_tcp
listen_tcp :: n.listen_tcp
set_option :: n.set_option

// Violet's resolver returns per-process IPv4 aliases. Never persist them.
resolve :: proc(host: string, port: int = 0) -> (Endpoint, n.Resolve_Error) {
	if len(host) == 0 || strings.contains(host, "\x00") || port < 0 || port > 65535 {
		return {}, .Unable_To_Resolve
	}
	name, alloc_err := strings.clone_to_cstring(host)
	if alloc_err != nil {return {}, .Allocation_Failure}
	defer delete(name)
	hints := p.addrinfo{ai_family = .INET, ai_socktype = .STREAM}
	res: ^p.addrinfo
	if p.getaddrinfo(name, nil, &hints, &res) != .NONE || res == nil {
		return {}, .Unable_To_Resolve
	}
	defer p.freeaddrinfo(res)
	addr := cast(^p.sockaddr_in)res.ai_addr
	ip := transmute(n.IP4_Address)addr.sin_addr.s_addr
	return {address = ip, port = port}, .None
}

dial_tcp :: proc(host: string, port: int, options := n.DEFAULT_TCP_OPTIONS) -> (TCP_Socket, Error) {
	ep, err := resolve(host, port)
	if err != nil {return {}, err}
	return n.dial_tcp(ep, options)
}

open_udp :: proc() -> (UDP_Socket, n.Create_Socket_Error) {
	return n.make_unbound_udp_socket(.IP4)
}

bind_udp :: proc(port: int, address := n.IP4_Any) -> (UDP_Socket, Error) {
	return n.make_bound_udp_socket(address, port)
}

fd :: proc(socket: n.Any_Socket) -> p.FD {
	return p.FD(n.any_socket_to_socket(socket))
}

poll :: proc(items: []p.pollfd, timeout_ms: i32 = 0) -> (int, p.Errno) {
	n_ready := p.poll(raw_data(items), p.nfds_t(len(items)), timeout_ms)
	if n_ready < 0 {return 0, p.errno()}
	return int(n_ready), .NONE
}

wait :: proc(socket: n.Any_Socket, timeout_ms: i32 = 0, writable := false) -> (bool, p.Errno) {
	item := p.pollfd{fd = fd(socket), events = {.IN}}
	if writable {item.events = {.OUT}}
	count, err := poll((cast([^]p.pollfd)&item)[:1], timeout_ms)
	if err != .NONE || count == 0 {return false, err}
	if .NVAL in item.revents {return false, .EBADF}
	// HUP/ERR are also ready. The next I/O reports EOF or the socket error.
	return true, .NONE
}

send_all :: proc(socket: TCP_Socket, data: []byte) -> (int, n.TCP_Send_Error) {
	sent := 0
	for sent < len(data) {
		count, err := send_tcp(socket, data[sent:])
		if err != nil {return sent, err}
		if count <= 0 {return sent, .Not_Connected}
		sent += count
	}
	return sent, .None
}

recv_exact :: proc(socket: TCP_Socket, data: []byte) -> (int, n.TCP_Recv_Error) {
	read := 0
	for read < len(data) {
		count, err := recv_tcp(socket, data[read:])
		if err != nil || count == 0 {return read, err}
		read += count
	}
	return read, .None
}
