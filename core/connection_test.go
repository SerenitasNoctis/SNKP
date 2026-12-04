package core

import (
	"io"
	"net"
	"testing"

	"github.com/metacubex/mihomo/adapter"
	"github.com/metacubex/mihomo/adapter/outbound"
	"github.com/metacubex/mihomo/constant"
	"github.com/metacubex/mihomo/tunnel"
	"github.com/metacubex/mihomo/tunnel/statistic"
)

func joinTestTrackers(t *testing.T, count int) {
	t.Helper()
	direct := outbound.NewDirectWithOption(outbound.DirectOption{Name: "DIRECT"})
	for i := 0; i < count; i++ {
		local, remote := net.Pipe()
		go func() { _, _ = io.Copy(io.Discard, remote) }()
		tracker := statistic.NewTCPTracker(
			outbound.NewConn(local, direct),
			statistic.DefaultManager,
			&constant.Metadata{},
			nil,
			0,
			0,
			false,
		)
		t.Cleanup(func() {
			_ = tracker.Close()
			_ = remote.Close()
		})
	}
}

func TestGetConnectionsLimitTakesTheNewestHead(t *testing.T) {
	before := handleGetConnectionCount()
	joinTestTrackers(t, 3)

	if got := handleGetConnectionCount(); got != before+3 {
		t.Fatalf("count = %d, want %d", got, before+3)
	}
	if got := len(handleGetConnections(2).Connections); got != 2 {
		t.Errorf("limited connections = %d, want 2", got)
	}
	if got := len(handleGetConnections(0).Connections); got != before+3 {
		t.Errorf("unlimited connections = %d, want %d", got, before+3)
	}
}

func TestGetConnectionsWithoutArgumentsReadsEveryConnection(t *testing.T) {
	before := handleGetConnectionCount()
	joinTestTrackers(t, 1)

	result, err := getConnectionsHandler(&MethodCall{Method: getConnectionsMethod})
	if err != nil {
		t.Fatalf("getConnections: %v", err)
	}
	snapshot, ok := result.(*statistic.Snapshot)
	if !ok {
		t.Fatalf("result = %T, want *statistic.Snapshot", result)
	}
	if got := len(snapshot.Connections); got != before+1 {
		t.Errorf("connections = %d, want %d", got, before+1)
	}
}

func TestProxyOnlyTrafficLeavesOutADirectProxyOfAnyName(t *testing.T) {
	direct := outbound.NewDirectWithOption(outbound.DirectOption{Name: "直连"})
	reject := outbound.NewRejectWithOption(outbound.RejectOption{Name: "HK"})
	tunnel.UpdateProxies(map[string]constant.Proxy{
		"直连": adapter.NewProxy(direct),
		"HK": adapter.NewProxy(reject),
	}, nil)
	t.Cleanup(func() { tunnel.UpdateProxies(nil, nil) })

	for _, test := range []struct {
		outbound constant.ProxyAdapter
		proxied  int64
	}{
		{direct, 0},
		{reject, 5},
	} {
		statistic.DefaultManager.ResetStatistic()
		local, remote := net.Pipe()
		go func() { _, _ = io.Copy(io.Discard, remote) }()
		tracker := statistic.NewTCPTracker(
			outbound.NewConn(local, test.outbound),
			statistic.DefaultManager,
			&constant.Metadata{},
			nil,
			0,
			0,
			true,
		)

		if _, err := tracker.Write([]byte("hello")); err != nil {
			t.Fatalf("write through %s: %v", test.outbound.Name(), err)
		}
		_ = tracker.Close()
		_ = remote.Close()

		all, _ := statistic.DefaultManager.TotalTraffic(false)
		proxied, _ := statistic.DefaultManager.TotalTraffic(true)
		if all != 5 || proxied != test.proxied {
			t.Errorf("%s: total %d, proxied %d; want 5 and %d", test.outbound.Name(), all, proxied, test.proxied)
		}
	}
	statistic.DefaultManager.ResetStatistic()
}
