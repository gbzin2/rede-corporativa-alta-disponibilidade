# TechCorp Network Lab - MikroTik + EVE-NG

## Visão Geral do Projeto

Laboratório de infraestrutura de redes corporativas simulando uma empresa (TechCorp) com matriz e duas filiais, construído em **EVE-NG** utilizando roteadores **MikroTik RouterOS (CHR)**. O projeto contempla redundância de internet, roteamento dinâmico entre sites, segmentação de rede por VLANs, provisionamento automático de IPs, autenticação de clientes via PPPoE e políticas de segurança/tráfego entre segmentos.

## Objetivo

Simular um ambiente real de rede corporativa multi-site, aplicando conceitos utilizados em provedores de internet e empresas com filiais distribuídas geograficamente, incluindo:

- Alta disponibilidade de internet (dupla operadora + failover automático)
- Interligação de filiais via roteamento dinâmico (OSPF)
- Segmentação de rede por departamento (VLANs)
- Provisionamento automático de endereços IP (DHCP)
- Simulação de provedor de internet servindo clientes via PPPoE
- Políticas de roteamento por origem (Policy-Based Routing)
- Isolamento de segurança entre segmentos de rede (firewall e filtros de roteamento)

## Topologia

```
                                   INTERNET
                                      |
              +-----------------------+-----------------------+
              |                                               |
        [Cloud/ISP-A]                                   [Cloud/ISP-B]
        100.64.0.0/30                                   100.64.0.4/30
              |                                               |
          ether4                                          ether5
              |                                               |
              +-----------------------+-----------------------+
                                      |
                              +===============+
                              |   R1 - MATRIZ  |
                              |  (Core Router) |
                              +===============+
                    ether1 |      ether2 |      ether3
                            |      (trunk)|            |
                       [R2-BH]         [SW1]        [R3-RJ]
                     10.0.12.0/30    VLANs 10/20/30/40   10.0.13.0/30
                            |            |                   |
                       192.168.20.0/24  PCs             192.168.30.0/24
                       (Filial BH)   TI/FIN/VOZ/Cliente  (Filial RJ)
```

### Componentes

| Equipamento | Função | Sub-rede/IP |
|---|---|---|
| R1 (Matriz-Core) | Roteador central, WAN dupla, OSPF, DHCP, PPPoE Server | Router-ID 1.1.1.1 |
| R2 (Filial BH) | Roteador de borda, LAN local | 192.168.20.0/24 - Router-ID 2.2.2.2 |
| R3 (Filial RJ) | Roteador de borda, LAN local | 192.168.30.0/24 - Router-ID 3.3.3.3 |
| SW1 (Matriz) | Switch de acesso com VLANs | Trunk para R1 |
| ISP-A / ISP-B | Provedores de internet simulados | 100.64.0.0/30 e 100.64.0.4/30 |

### VLANs (Matriz)

| VLAN | Departamento | Rede |
|---|---|---|
| 10 | TI | 192.168.10.0/27 |
| 20 | Financeiro | 192.168.10.32/27 |
| 30 | Voz | 192.168.10.64/27 |
| 40 | Cliente PPPoE | 192.168.40.0/24 |

## Etapas Implementadas

### 1. Roteamento Estático dos Provedores
Rotas default estáticas no R1 apontando para os gateways de cada provedor (ISP-A e ISP-B), com distâncias diferentes para definir prioridade primária/backup.

### 2. Redundância com Netwatch
Monitoramento contínuo dos gateways dos provedores. Em caso de falha de um link, o Netwatch aciona scripts para desabilitar/habilitar rotas automaticamente, garantindo failover sem intervenção manual.

### 3. OSPF entre Matriz e Filiais
Área backbone única conectando R1, R2 e R3. Redes locais e VLANs anunciadas via OSPF, com redistribuição da rota default para que as filiais tenham acesso à internet através da matriz. Interfaces WAN configuradas como passive para evitar vazamento de rotas públicas.

### 4. VLANs (Segmentação)
Quatro VLANs criadas na matriz para isolar tráfego de TI, Financeiro, Voz e Clientes PPPoE, configuradas via Bridge VLAN Table (portas tagged/untagged) e PVID nas portas de acesso do switch.

### 5. DHCP nas VLANs
Um DHCP Server por VLAN no R1, cada um com pool de IPs e gateway específico, evitando conflito entre segmentos.

### 6. Servidor PPPoE
PPPoE Server configurado no R1 para autenticar clientes na VLAN 40, simulando o cenário de um provedor de internet entregando conexão a um cliente final.

### 7. Isolamento de Segurança entre VLANs
Regras de firewall filter (chain forward) utilizando address-lists para impedir comunicação cruzada entre VLANs internas (TI, Financeiro, Voz).

### 8. Policy-Based Routing (Filiais por Link Diferente)
Uso de mangle (mark-routing) para forçar o tráfego da Filial BH a sair pelo LINK2 e o tráfego da Filial RJ a sair pelo LINK1, com rotas de contingência em caso de falha do link preferido.

### 9. Bloqueio de Acesso das Filiais às VLANs Internas
Implementado via routing filter (ospf-in) no R2 e R3, rejeitando o aprendizado das rotas das VLANs internas da matriz — solução mais "limpa" que remove as rotas da tabela de roteamento, em vez de apenas bloquear o tráfego via firewall.

## Principais Desafios Resolvidos

Durante a implementação, alguns problemas reais de configuração foram identificados e corrigidos, reforçando o aprendizado prático:

- **PVID ausente nas portas de acesso**: mesmo com a VLAN corretamente cadastrada na Bridge VLAN Table, PCs não conseguiam comunicação até o PVID ser configurado na porta física correspondente.
- **Gateway de DHCP cruzado entre VLANs**: um DHCP Network apontando para o gateway de outra VLAN causava falha de ping mesmo com IP corretamente atribuído.
- **Rota default não redistribuída no OSPF**: filiais tinham conectividade interna via OSPF, mas sem acesso à internet até a redistribuição da rota estática ser habilitada na instância OSPF.
- **Rotas de VLANs bloqueadas mas ainda visíveis na tabela**: firewall filter bloqueia o tráfego, mas não remove a rota da tabela de roteamento — resolvido utilizando routing filters (ospf-in) para rejeitar a importação das rotas específicas.

## Tecnologias Utilizadas

- EVE-NG (emulador de topologias de rede)
- MikroTik RouterOS (CHR)
- OSPF (Open Shortest Path First)
- VLANs 802.1Q
- DHCP Server
- PPPoE Server
- Firewall Filter / NAT / Mangle
- Routing Filters (route-map style)
- Netwatch (monitoramento e failover)

## Testes de Validação

| Teste | Resultado esperado |
|---|---|
| PC de qualquer VLAN → 8.8.8.8 | Sucesso (internet via matriz) |
| PC-TI → PC-Financeiro | Falha (isolamento entre VLANs) |
| PC-BH → tracert 8.8.8.8 | Saída via LINK2 (ISP-B) |
| PC-RJ → tracert 8.8.8.8 | Saída via LINK1 (ISP-A) |
| R2/R3 → ping VLANs internas da matriz | Falha (rota removida via filtro OSPF) |
| Queda de um link WAN | Failover automático via Netwatch |

## Autor

Gabriel Barroso - Estudante de Redes/TI, Juiz de Fora - MG
