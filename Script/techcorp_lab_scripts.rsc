# ================================================================
# LABORATORIO TECHCORP - SCRIPTS COMPLETOS ROUTEROS (MIKROTIK)
# ================================================================

# ================================================================
# R1 - MATRIZ CORE
# ================================================================

# --- Enderecamento basico das interfaces ---
/ip address
add address=100.64.0.2/30 interface=ether4-LINK1 comment="ISP-A"
add address=100.64.0.6/30 interface=ether5-LINK2 comment="ISP-B"
add address=10.0.12.1/30 interface=ether1-FILIAL-BH comment="Link BH"
add address=10.0.13.1/30 interface=ether3-FILIAL-RJ comment="Link RJ"

/interface bridge
add name=loopback

/ip address
add address=1.1.1.1/32 interface=loopback comment="Router-ID R1"

# --- Roteamento estatico dos provedores ---
/ip route
add dst-address=0.0.0.0/0 gateway=100.64.0.1 distance=1 comment="ISP-A primario"
add dst-address=0.0.0.0/0 gateway=100.64.0.5 distance=2 comment="ISP-B backup"

# --- Netwatch (redundancia) ---
/tool netwatch
add host=100.64.0.1 interval=10s \
  down-script=":log warning \"ISP-A caiu, usando ISP-B\"" \
  up-script=":log warning \"ISP-A voltou\""
add host=100.64.0.5 interval=10s \
  down-script=":log warning \"ISP-B caiu, usando ISP-A\"" \
  up-script=":log warning \"ISP-B voltou\""

# --- Bridge com VLAN filtering (trunk para SW1) ---
/interface bridge
add name=bridge1 vlan-filtering=yes

/interface bridge port
add bridge=bridge1 interface=ether2-SW1

/interface vlan
add name=vlan10 vlan-id=10 interface=bridge1
add name=vlan20 vlan-id=20 interface=bridge1
add name=vlan30 vlan-id=30 interface=bridge1
add name=vlan40 vlan-id=40 interface=bridge1

/ip address
add address=192.168.10.1/27 interface=vlan10 comment="Gateway VLAN10 - TI"
add address=192.168.10.33/27 interface=vlan20 comment="Gateway VLAN20 - FIN"
add address=192.168.10.65/27 interface=vlan30 comment="Gateway VLAN30 - VOZ"
add address=192.168.40.1/24 interface=vlan40 comment="Gateway VLAN40 - CLIENTE PPPoE"

# --- OSPF ---
/routing ospf instance
add name=default router-id=1.1.1.1 redistribute=static

/routing ospf area
add name=backbone area-id=0.0.0.0 instance=default

/routing ospf interface-template
add area=backbone interfaces=ether1-FILIAL-BH,ether3-FILIAL-RJ,vlan10,vlan20,vlan30,vlan40
add area=backbone interfaces=ether4-LINK1,ether5-LINK2 passive=yes

# --- DHCP Server por VLAN ---
/ip pool
add name=pool-vlan10 ranges=192.168.10.2-192.168.10.30
add name=pool-vlan20 ranges=192.168.10.34-192.168.10.62
add name=pool-vlan30 ranges=192.168.10.66-192.168.10.94
add name=pool-vlan40 ranges=192.168.40.2-192.168.40.254

/ip dhcp-server network
add address=192.168.10.0/27 gateway=192.168.10.1 dns-server=8.8.8.8
add address=192.168.10.32/27 gateway=192.168.10.33 dns-server=8.8.8.8
add address=192.168.10.64/27 gateway=192.168.10.65 dns-server=8.8.8.8
add address=192.168.40.0/24 gateway=192.168.40.1 dns-server=8.8.8.8

/ip dhcp-server
add name=dhcp-vlan10 interface=vlan10 address-pool=pool-vlan10 disabled=no
add name=dhcp-vlan20 interface=vlan20 address-pool=pool-vlan20 disabled=no
add name=dhcp-vlan30 interface=vlan30 address-pool=pool-vlan30 disabled=no
add name=dhcp-vlan40 interface=vlan40 address-pool=pool-vlan40 disabled=no

# --- Bridge VLAN table (tagged/untagged) ---
/interface bridge vlan
add bridge=bridge1 vlan-ids=10 tagged=ether2-SW1 untagged=""
add bridge=bridge1 vlan-ids=20 tagged=ether2-SW1 untagged=""
add bridge=bridge1 vlan-ids=30 tagged=ether2-SW1 untagged=""
add bridge=bridge1 vlan-ids=40 tagged=ether2-SW1 untagged=""

# --- PPPoE Server (para cliente na VLAN40) ---
/ppp profile
add name=pppoe-profile local-address=192.168.40.1 dns-server=8.8.8.8 remote-address=pool-vlan40

/interface pppoe-server server
add interface=vlan40 service-name=techcorp-pppoe default-profile=pppoe-profile disabled=no

/ppp secret
add name=cliente1 password=123456 service=pppoe profile=pppoe-profile

# --- NAT (saida internet) ---
/ip firewall nat
add chain=srcnat action=masquerade out-interface=ether4-LINK1
add chain=srcnat action=masquerade out-interface=ether5-LINK2

# --- Isolamento entre VLANs (firewall filter) ---
/ip firewall address-list
add list=VLAN10 address=192.168.10.0/27
add list=VLAN20 address=192.168.10.32/27
add list=VLAN30 address=192.168.10.64/27
add list=VLAN40 address=192.168.40.0/24

/ip firewall filter
add chain=forward src-address-list=VLAN10 dst-address-list=VLAN20 action=drop
add chain=forward src-address-list=VLAN20 dst-address-list=VLAN10 action=drop
add chain=forward src-address-list=VLAN10 dst-address-list=VLAN30 action=drop
add chain=forward src-address-list=VLAN30 dst-address-list=VLAN10 action=drop
add chain=forward src-address-list=VLAN20 dst-address-list=VLAN30 action=drop
add chain=forward src-address-list=VLAN30 dst-address-list=VLAN20 action=drop

# --- Policy-Based Routing: filiais saindo por links diferentes ---
/ip firewall mangle
add chain=prerouting src-address=192.168.20.0/24 action=mark-routing new-routing-mark=to-link2 passthrough=no comment="BH sai por LINK2"
add chain=prerouting src-address=192.168.30.0/24 action=mark-routing new-routing-mark=to-link1 passthrough=no comment="RJ sai por LINK1"

/ip route
add dst-address=0.0.0.0/0 gateway=100.64.0.5 routing-mark=to-link2 distance=1 comment="BH -> ISP-B primario"
add dst-address=0.0.0.0/0 gateway=100.64.0.1 routing-mark=to-link2 distance=2 comment="BH -> ISP-A backup"
add dst-address=0.0.0.0/0 gateway=100.64.0.1 routing-mark=to-link1 distance=1 comment="RJ -> ISP-A primario"
add dst-address=0.0.0.0/0 gateway=100.64.0.5 routing-mark=to-link1 distance=2 comment="RJ -> ISP-B backup"


# ================================================================
# SW1 - SWITCH DE ACESSO MATRIZ
# ================================================================

/interface bridge
add name=bridge1 vlan-filtering=yes

/interface bridge port
add bridge=bridge1 interface=ether1 comment="Trunk para R1"
add bridge=bridge1 interface=ether2 pvid=10 comment="PC-TI-01"
add bridge=bridge1 interface=ether3 pvid=10 comment="PC-TI-02"
add bridge=bridge1 interface=ether4 pvid=20 comment="PC-FIN-01"
add bridge=bridge1 interface=ether5 pvid=20 comment="PC-FIN-02"
add bridge=bridge1 interface=ether6 pvid=30 comment="PC-VOZ-01"
add bridge=bridge1 interface=ether7 pvid=40 comment="CPE-PPPoE"
add bridge=bridge1 interface=ether8 pvid=40 comment="PC-CLIENTE-01"

/interface bridge vlan
add bridge=bridge1 vlan-ids=10 tagged=ether1 untagged=ether2,ether3
add bridge=bridge1 vlan-ids=20 tagged=ether1 untagged=ether4,ether5
add bridge=bridge1 vlan-ids=30 tagged=ether1 untagged=ether6
add bridge=bridge1 vlan-ids=40 tagged=ether1 untagged=ether7,ether8


# ================================================================
# R2 - FILIAL BH
# ================================================================

/ip address
add address=10.0.12.2/30 interface=ether1 comment="Link Matriz"
add address=192.168.20.1/24 interface=ether2 comment="Gateway LAN BH"

/ip address
add address=2.2.2.2/32 interface=loopback comment="Router-ID R2"

/routing ospf instance
add name=default router-id=2.2.2.2 redistribute=static

/routing ospf area
add name=backbone area-id=0.0.0.0 instance=default

/routing ospf interface-template
add area=backbone interfaces=ether1,ether2

/ip pool
add name=pool-bh ranges=192.168.20.10-192.168.20.254

/ip dhcp-server network
add address=192.168.20.0/24 gateway=192.168.20.1 dns-server=8.8.8.8

/ip dhcp-server
add name=dhcp-bh interface=ether2 address-pool=pool-bh disabled=no


# ================================================================
# R3 - FILIAL RJ
# ================================================================

/ip address
add address=10.0.13.2/30 interface=ether1 comment="Link Matriz"
add address=192.168.30.1/24 interface=ether2 comment="Gateway LAN RJ"

/ip address
add address=3.3.3.3/32 interface=loopback comment="Router-ID R3"

/routing ospf instance
add name=default router-id=3.3.3.3 redistribute=static

/routing ospf area
add name=backbone area-id=0.0.0.0 instance=default

/routing ospf interface-template
add area=backbone interfaces=ether1,ether2

/ip pool
add name=pool-rj ranges=192.168.30.10-192.168.30.254

/ip dhcp-server network
add address=192.168.30.0/24 gateway=192.168.30.1 dns-server=8.8.8.8

/ip dhcp-server
add name=dhcp-rj interface=ether2 address-pool=pool-rj disabled=no

# ================================================================
# COMANDOS DE TESTE / VALIDACAO
# ================================================================
# No R1: /ip route print          -> confirmar rotas default e OSPF aprendidas
# No R1: /routing ospf neighbor print -> confirmar vizinhos BH e RJ
# No R2/R3: ping 8.8.8.8          -> confirmar internet via matriz
# No PC (VPCS): dhcp              -> confirmar IP/gateway/DNS corretos
# No PC (VPCS): ping 8.8.8.8      -> confirmar NAT e rota completa funcionando
# No PC-TI: ping PC-FIN           -> deve FALHAR (isolamento VLAN)
# No PC-BH: tracert 8.8.8.8       -> deve sair via 100.64.0.5 (LINK2)
# No PC-RJ: tracert 8.8.8.8       -> deve sair via 100.64.0.1 (LINK1)
