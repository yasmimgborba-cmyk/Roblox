# Type or Die — versão Hardcore/Tóxica (Yas)

Abra **TypeOrDie_Hardcore.rbxl** no Roblox Studio.

## O que mudou
- **Pets:** os slots 1–6 do PetShop mostram os pets que dá pra ganhar nos ovos (nome, ovo de onde vem e chance de sair) e trocam a cada 5 minutos. O botão **Buy** abre a janela de Pets já no ovo daquele pet. Cada pet equipado dá **blocos extras por palavra** e uma **chance de não perder HP**. Os pets também seguem o jogador num tamanho maior.
- **HUD hardcore:** barra de HP (verde, amarelo e vermelho) embaixo do card da palavra, com ícone de escudo. Quando perde HP, a tela pisca vermelho e treme. Na última vida, a barra pulsa.
- **Sabotagem:** quem é sabotado leva gosmas de slime verde escorrendo na tela, com o aviso "SLIMED BY…".
- **Blocos da loja:** 17 skins no tema tóxico (Toxic Waste, Biohazard, Blood Lava, Reactor Core…).
- **Painéis:** rankings, recompensas diárias, presentes e loja com nomes e cores no tema.
- **Mapa:** barris de lixo tóxico com fumaça, poças de slime, placas e postes de perigo piscando em volta da lava. Tudo é criado pelo script `ServerScriptService/MapDressing`.
- **Ícones:** pasta `icons/`. São os ícones originais refeitos no tema; os de Hints foram feitos do zero, porque os originais vieram corrompidos.

## Game passes e produtos (pra você)
1. Publique o jogo (File → Publish to Roblox As…) e ative "Allow Studio Access to API Services".
2. No Creator Dashboard, crie os 3 game passes e os 15 produtos, usando os ícones da pasta `icons/`.
3. Cole os IDs em `ReplicatedStorage/Shared/ProductConfig`. Por enquanto estão todos com `Id=0`: no Studio a compra sai grátis pra testar; no servidor ao vivo aparece "not available yet".

Os scripts editados ficam em `src/`. O `tools/build.py` remonta o .rbxl a partir deles.
