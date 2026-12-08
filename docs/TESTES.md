# Plano de validação (Fase 4)

Marque cada item com data e responsável. Use duas máquinas: **A = cliente**, **B = técnico**.

## 1. Servidor (já validado na implantação de 08/12/2026)

- [x] `monitor.sh status`: os dois containers `healthy`
- [x] 21115/tcp, 21116/tcp, 21117/tcp acessíveis de fora; 21116/udp escutando
- [x] https://suporte.bsitecnologia.com.br → 200; HTTP → 301 para HTTPS
- [x] Sites existentes na VPS (bsitecnologia.com.br, cobranca.) seguem respondendo
- [x] 21114/21118/21119 **inacessíveis** de fora (bloqueadas pelo UFW)

## 2. Aplicativo do Cliente (A)

- [ ] Download pela página → o SHA-256 confere com `SHA256SUMS.txt`
- [ ] Abre sem instalar; mostra o logo BSI Remote, status **Pronto**, ID e senha de 6 dígitos
- [ ] Interface em português mesmo com o Windows em inglês
- [ ] "Copiar ID" / "Copiar senha" copiam sem espaços; "Enviar pelo WhatsApp" abre com a mensagem certa
- [ ] Sem botão de configurações e sem campo de servidor/chave em lugar nenhum
- [ ] Tema escuro do Windows → app em tema escuro, logo legível

## 3. Conexão (B → A)

- [ ] B conecta com ID + senha temporária
- [ ] B conecta **sem** senha → janela em A com Aceitar/Recusar; Recusar bloqueia; Aceitar libera
- [ ] Senha errada 6× seguidas → bloqueio ("Too many wrong attempts")
- [ ] A vê a janela de sessão ativa o tempo todo; "Desconectar" em A encerra na hora
- [ ] Depois da sessão, a senha temporária muda
- [ ] Mouse, teclado, atalhos (Ctrl+Alt+Del pela barra), área de transferência de texto
- [ ] Transferência de arquivos nos dois sentidos (arquivo de 1 GB)
- [ ] Alternar monitores (A com 2 monitores), tela cheia, qualidade Melhor/Equilibrada/Baixa
- [ ] Duas sessões simultâneas (B → A e B → C em abas)
- [ ] Recentes e Favoritos em B; renomear o par para "Empresa X — Recepção"

## 4. Redes

| Cenário | P2P ou relay? (ícone na sessão) | Latência | OK |
|---|---|---|---|
| A e B na mesma LAN | | | |
| A em fibra residencial, B em outra rede | | | |
| A em 4G (CGNAT), B em fibra | | | |
| A e B em 4G (CGNAT nos dois) | relay esperado | | |
| A atrás de firewall corporativo (só 80/443 de saída) | deve falhar; documentar | | |

Durante os testes de relay, rode `monitor.sh status` na VPS e anote o tráfego da 21117.

## 5. Instalador (A)

- [ ] Setup pede UAC, mostra os avisos, instala em `C:\Program Files\BSI-Remote`
- [ ] Serviço `BSI-Remote` em execução e automático (`services.msc`)
- [ ] Atalho na área de trabalho só se marcado; bandeja ao logar só se marcado
- [ ] Acesso não supervisionado: B conecta com a senha permanente sem ninguém em A
- [ ] Acesso na tela de login e em janela UAC
- [ ] B → "Reiniciar remoto" → A reinicia → B reconecta
- [ ] Desinstalar por Configurações > Aplicativos: remove serviço, pasta, atalhos e entrada

## 6. Desempenho (anotar)

| Métrica | Repouso | 1 sessão P2P | 1 sessão relay | 3 sessões |
|---|---|---|---|---|
| RAM app Cliente (A) | | | | |
| CPU app Cliente (A) | | | | |
| RAM/CPU hbbs+hbbr (VPS) | ~8 MB / <1 % | | | |
| Banda na VPS (21117) | 0 | ~0 | | |

## 7. Sistemas

- [ ] Windows 10 22H2 x64
- [ ] Windows 11 23H2/24H2 x64
- [ ] Antivírus comuns (Defender, Kaspersky, Avast): registrar falsos positivos e enviar o arquivo para análise
