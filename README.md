# Salvador Drive 3D

Jogo 3D de dirigir e passear pela Barra, Salvador: Farol da Barra, Porto da Barra, orla, praia, gente viva, descer do carro, conversar, pegar moto/patinete/carro.

## Como publicar
1. Este repositório no GitHub.
2. Vercel: importar o repositório, deploy automático a cada atualização.
3. Supabase: rodar `supabase-schema.sql` no SQL Editor para o multiplayer em tempo real.

## Atualizações
Tudo que atualizar no Space do jogo é exportado, enviado para este repositório e a Vercel faz deploy automático.

- 2026-12-21: correção do erro do minimapa (g.beginPath), qualidade adaptativa p/ reduzir travamento, sala multiplayer até 5 pessoas e garupa na moto (jogador e pessoa da rua).
- 2026-12-21: física de batida (pedestre voa e levanta, carro vira/rola/capota e destomba), CHAMAR sempre visível e confiável, buzina que chama p/ carona/garupa, voz WebRTC na sala até 5 com MIC e mutar por pessoa.
- 2026-12-21: minimapa com nome/distância/direção de cada jogador, lista clicável no topo com rota pelas ruas até a pessoa, ruas auditadas (árvore/poste fora da pista), estacionados no sentido do fluxo, semáforos na orla e rua do meio e trânsito na mão direita brasileira (CTB).
- 2026-12-21: sinalização completa (setas no chão, placas de destino Barra/Farol/Porto/Ondina/Rio Vermelho/Centro, PARE/dê preferência/30/40/proibido estacionar, faixas e vagas), expansão costeira jogável Barra → Ondina → Rio Vermelho com quarteirões/praias/banhistas/trânsito e rota/minimapa atualizados, praia sem barreira (areia pesada, carro entra na água, flutua, afunda, motor apaga, jogador nada e carro é resgatado), píer da Barra com lancha Baía Azul e jet ski pilotáveis, passageiro/garupa, esteira/espuma, colisão com píer/boias, vista da costa do mar e sincronização multiplayer.
- 2026-12-21: sirene da polícia corrigida — despiste por distância/tempo sem infração/sair do carro e correr/entrar no mar, viatura travada desiste e volta pra patrulha sem teleportar, sirene só de viatura próxima perseguindo com volume por distância e zero longe/pausado/despistado, sem sirene fantasma na sala.
- 2026-12-21: polícia realista — viaturas patrulham vias/esquinas com luz apagada e só perseguem se policial perto realmente viu a infração (distância, ângulo e linha de visão; prédio bloqueia) ou se motorista/pedestre testemunha denunciar com atraso e a viatura for ao local e localizar o jogador. Sem testemunha: sem estrela/sirene/viatura mágica. Vale p/ vermelho, tomar carro, atropelamento, batida forte/fuga e contramão perigosa; HUD mostra o motivo (polícia viu/denúncia/sem testemunha) e reincidência aumenta denúncia e patrulha na área.
- 2026-12-21: Ilha da Baía visitável pelo mar (limite expandido, píer próprio, vila, barracas, banheiros, pousada, mata, trilha em loop, mirante, moradores/pescadores/banhistas, minimapa/rota e sincronização da sala), sons procedurais WebAudio por veículo (popular, sedã, SUV/picape, moto, lancha, jet ski e patinete; RPM/carga/ré/troca de marcha, água/esteira e veículo remoto por distância, sem baixar áudio protegido), compatibilidade ampla Android/iPhone/outras marcas com qualidade Simples/Médio/Alto/Ultra detectada por GPU/tela/memória e adaptada por FPS, área segura/notch, retrato/paisagem e tela cheia quando o navegador permite. PWA instalável sem loja: manifest, ícones 192/512 maskable, botão INSTALAR APP quando o navegador oferece, instrução Safari iPhone/iPad, service worker com cache versionado e aviso de atualização sem apagar ajustes/código da sala; jogo solo abre offline do cache, multiplayer/voz precisam de internet e nunca são cacheados.
- 2026-12-21: conversa com pessoa da rua redesenhada compacta na parte inferior/lateral, sem cobrir cabeça/balão nem botões essenciais; última resposta legível dentro da janela e no balão, opções rápidas menores em fileira rolável, campo de fala e minimizar/fechar em retrato e paisagem.
