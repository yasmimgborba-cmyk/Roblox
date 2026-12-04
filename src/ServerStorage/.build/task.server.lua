Dimension: 3D. Jogo de sobrevivência com tema tóxico, dificuldade selecionável, lava crescente e névoa verde; Companion Pets permite equipar um pet que segue o jogador.
User selected: seis pets diferentes — adicionar mais três.

**Scene:** Atribua os modelos disponíveis a papéis de pet na Petshop:
- `game.ServerStorage.AgentArt.AcidGecko`: gecko companheiro, aprox. 1.95 x 2.90 x 3 studs.
- `game.ServerStorage.AgentArt.ToxicSlime`: slime companheiro, aprox. 2.36 x 3 x 2.36 studs.
- `game.ServerStorage.AgentArt.GlowMoth`: mariposa companheira, aprox. 3 x 1.90 x 1.81 studs.
- `game.ServerStorage.AgentArt.GlowBat`: pet voador, aprox. 3 x 1.90 x 1.19 studs.
- `game.ServerStorage.AgentArt.AcidScorpion`: escorpião companheiro, aprox. 1.92 x 1.65 x 3 studs.
- `game.ServerStorage.AgentArt.SwampFrog`: anfíbio companheiro, aprox. 2.14 x 2.19 x 3 studs.

**UI:** Petshop: mostrar exatamente um pet diferente em cada slot: slot 1 Acid Gecko; slot 2 Toxic Slime; slot 3 Glow Moth; slot 4 Glow Bat; slot 5 Acid Scorpion; slot 6 Swamp Frog. Não deixar slot vazio, colocar mais de um pet em qualquer slot, nem manter pet sobrando fora desses seis slots. Selecionar um slot equipa seu pet; preservar a opção atual de desequipar.

**Scripting:** Conecte cada slot ao modelo correspondente. Manter no máximo um pet equipado por jogador; o pet escolhido segue seu dono e trocar/desequipar remove a cópia anterior. Mantenha o comportamento existente de seguir e não altere o restante do jogo.
