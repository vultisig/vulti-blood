// Put INTO a copy of wireguard-go's package device (../../build-go.sh): the
// module's own files stay as they are, and these few functions call the
// unexported ones among them. In VNSeal the lines that
// write the header and the padding are RoutineEncryption's (send.go), and
// VNAccept's order is RoutineHandshake's (receive.go):
//
//	SPDX-License-Identifier: MIT
//	Copyright (C) 2017-2023 WireGuard LLC. All Rights Reserved.
package device

import (
	"encoding/binary"
	"time"

	"github.com/tailscale/wireguard-go/tai64n"
)

func VNKDF(key, input []byte) []byte {
	var a, b, c [32]byte
	var o []byte
	KDF1(&a, key, input)
	o = append(o, a[:]...)
	KDF2(&a, &b, key, input)
	o = append(append(o, a[:]...), b[:]...)
	KDF3(&a, &b, &c, key, input)
	o = append(append(append(o, a[:]...), b[:]...), c[:]...)
	HMAC2(&a, key, input, key)
	return append(o, a[:]...)
}

func VNPublic(sk [32]byte) (pk [32]byte) { return (*NoisePrivateKey)(&sk).publicKey() }

// VNRun marks a peer as running without its goroutines: for the message functions alone.
func (peer *Peer) VNRun() { peer.runningState.isRunning.Store(true) }

func (peer *Peer) VNStop() { peer.runningState.isRunning.Store(false) }

func (peer *Peer) VNInitiation() ([]byte, error) {
	m, err := peer.device.CreateMessageInitiation(peer)
	if err != nil {
		return nil, err
	}
	b := make([]byte, MessageInitiationSize)
	if err := m.marshal(b); err != nil {
		return nil, err
	}
	peer.cookieGenerator.AddMacs(b)
	return b, nil
}

func (peer *Peer) VNResponse() ([]byte, error) {
	m, err := peer.device.CreateMessageResponse(peer)
	if err != nil {
		return nil, err
	}
	b := make([]byte, MessageResponseSize)
	if err := m.marshal(b); err != nil {
		return nil, err
	}
	peer.cookieGenerator.AddMacs(b)
	return b, peer.BeginSymmetricSession()
}

// VNAccept takes a first message or an answer; whether it was good.
func (device *Device) VNAccept(b []byte) bool {
	if len(b) != MessageInitiationSize && len(b) != MessageResponseSize || !device.cookieChecker.CheckMAC1(b) {
		return false
	}
	if len(b) == MessageInitiationSize {
		var m MessageInitiation
		return m.unmarshal(b) == nil && device.ConsumeMessageInitiation(&m, nil) != nil
	}
	var m MessageResponse
	if m.unmarshal(b) != nil {
		return false
	}
	peer, _ := device.ConsumeMessageResponse(&m)
	return peer != nil && peer.BeginSymmetricSession() == nil
}

// VNForgive lets the next first message come at once.
func (peer *Peer) VNForgive() { peer.handshake.lastInitiationConsumption = time.Time{} }

func (peer *Peer) VNDevice() *Device { return peer.device }

// VNForget lets a first message with the same time stamp count again: for timing alone.
func (peer *Peer) VNForget() {
	peer.VNForgive()
	peer.handshake.lastTimestamp = tai64n.Timestamp{}
}

func (device *Device) VNSetMAC1(b []byte, to [32]byte) {
	var g CookieGenerator
	g.Init(to)
	g.AddMacs(b)
}

func (device *Device) VNCookieReply(b []byte) []byte {
	r, err := device.cookieChecker.CreateReply(b, binary.LittleEndian.Uint32(b[4:]), []byte{1, 2, 3, 4})
	if err != nil {
		panic(err)
	}
	o := make([]byte, MessageCookieReplySize)
	_ = r.marshal(o)
	return o
}

func (peer *Peer) VNTakeCookie(b []byte) bool {
	var m MessageCookieReply
	return m.unmarshal(b) == nil && m.Type == MessageCookieReplyType && peer.device.indexTable.Lookup(m.Receiver).peer == peer &&
		peer.cookieGenerator.ConsumeReply(&m)
}

// VNKeypair is the newest session.
func (peer *Peer) VNKeypair() *Keypair {
	if n := peer.keypairs.next.Load(); n != nil {
		return n
	}
	return peer.keypairs.current
}

func VNSeal(kp *Keypair, buf, inner []byte) []byte {
	counter := kp.sendNonce.Add(1) - 1
	b := append(buf[:0], make([]byte, MessageTransportHeaderSize)...)
	binary.LittleEndian.PutUint32(b[0:], MessageTransportType)
	binary.LittleEndian.PutUint32(b[4:], kp.remoteIndex)
	binary.LittleEndian.PutUint64(b[8:], counter)
	b = append(b, inner...)
	b = append(b, make([]byte, calculatePaddingSize(len(inner), 1280))...)
	var nonce [12]byte
	binary.LittleEndian.PutUint64(nonce[4:], counter)
	return kp.send.Seal(b[:MessageTransportHeaderSize], nonce[:], b[MessageTransportHeaderSize:], nil)
}

func VNOpen(kp *Keypair, b []byte) ([]byte, bool) {
	var nonce [12]byte
	copy(nonce[4:], b[8:16])
	p, err := kp.receive.Open(b[16:16], nonce[:], b[16:], nil)
	return p, err == nil && kp.replayFilter.ValidateCounter(binary.LittleEndian.Uint64(b[8:]), RejectAfterMessages)
}

// VNUnderLoad makes the device think it is, for a while.
func (device *Device) VNUnderLoad(d time.Duration) {
	device.rate.underLoadUntil.Store(time.Now().Add(d).UnixNano())
}
