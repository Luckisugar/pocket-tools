import os
import random
from PIL import Image, ImageDraw

print("✅ Script started, generating images...")


# --- Configurações ---
LARGURA_IMG = 300
ALTURA_IMG = 400
COR_FUNDO = (240, 240, 240)  # Cinza claro neutro
DIRETORIO_SAIDA = "dataset_tijolos_esquerda" # Alterado para tijolos
NUMERO_DE_IMAGENS = 2000  # Quantas imagens você quer gerar
MAX_BLOCOS = 120  # Número máximo de blocos por imagem

# --- Dimensões do Bloco Isométrico ---
# Essas dimensões definem o "tamanho" de um passo na grade isométrica
LARGURA_TILE = 32
ALTURA_TILE = 16
ALTURA_BLOCO = 20  # Altura visual de cada bloco empilhado

# --- Cores dos Tijolos ---
CORES = [
    (188, 79, 79),  # Vermelho-tijolo
]

def desenhar_furos_na_face_esquerda(draw, x, y, cor_face):
    """Desenha 6 furos na face esquerda do bloco."""
    # Cor dos furos (mais escura que a face)
    cor_furo = tuple(int(c * 0.5) for c in cor_face)
    outline_furo = tuple(int(c * 0.4) for c in cor_face)

    # Parâmetros dos furos
    raio_x_furo = LARGURA_TILE / 15
    raio_y_furo = ALTURA_TILE / 15

    # Vetores que definem a face esquerda a partir do canto superior esquerdo
    meia_largura = LARGURA_TILE / 2
    meia_altura = ALTURA_TILE / 2
    p_topo_esquerdo = (x - meia_largura, y)
    
    # Vetor ao longo da "largura" da face
    vetor_u = (meia_largura, meia_altura)
    # Vetor ao longo da "altura" da face
    vetor_v = (0, ALTURA_BLOCO)

    # Posições para os centros dos furos (2 colunas, 3 linhas)
    posicoes_u = [1/3, 2/3]
    posicoes_v = [1/4, 2/4, 3/4]

    for u in posicoes_u:
        for v in posicoes_v:
            # Calcula o centro do furo usando os vetores
            centro_x = p_topo_esquerdo[0] + u * vetor_u[0]
            centro_y = p_topo_esquerdo[1] + u * vetor_u[1] + v * vetor_v[1]

            # Define a caixa delimitadora da elipse
            bbox = [
                (centro_x - raio_x_furo, centro_y - raio_y_furo),
                (centro_x + raio_x_furo, centro_y + raio_y_furo)
            ]
            
            # Desenha o furo
            draw.ellipse(bbox, fill=cor_furo, outline=outline_furo)


def desenhar_tijolo_isometrico(draw, x, y, cor):
    """
    Desenha um único tijolo isométrico nas coordenadas de tela (x, y).
    O ponto (x, y) é o centro do topo do tijolo.
    """
    # Cores para as faces (baseado na cor principal)
    cor_clara = tuple(min(255, int(c * 1.2)) for c in cor) # Topo
    cor_escura = tuple(int(c * 0.7) for c in cor) # Esquerda
    cor_direita = cor # Direita

    meia_largura = LARGURA_TILE / 2
    meia_altura = ALTURA_TILE / 2

    # Pontos do polígono do topo
    topo = [
        (x, y - meia_altura),
        (x + meia_largura, y),
        (x, y + meia_altura),
        (x - meia_largura, y)
    ]

    # Pontos do polígono da face esquerda
    face_esquerda = [
        (x - meia_largura, y),
        (x, y + meia_altura),
        (x, y + meia_altura + ALTURA_BLOCO),
        (x - meia_largura, y + ALTURA_BLOCO)
    ]

    # Pontos do polígono da face direita
    face_direita = [
        (x + meia_largura, y),
        (x, y + meia_altura),
        (x, y + meia_altura + ALTURA_BLOCO),
        (x + meia_largura, y + ALTURA_BLOCO)
    ]

    # Desenha as faces
    draw.polygon(topo, fill=cor_clara, outline=(50, 50, 50))
    draw.polygon(face_esquerda, fill=cor_escura, outline=(50, 50, 50))
    draw.polygon(face_direita, fill=cor_direita, outline=(50, 50, 50))
    
    # Desenha os furos na face esquerda
    desenhar_furos_na_face_esquerda(draw, x, y, cor_escura)


def converter_grid_para_iso(grid_x, grid_y, grid_z=0):
    """
    Converte coordenadas de uma grade 2D (x, y) + altura (z)
    para coordenadas de tela 2D (iso_x, iso_y) para a projeção isométrica.
    """
    iso_x = (grid_x - grid_y) * (LARGURA_TILE / 2)
    iso_y = (grid_x + grid_y) * (ALTURA_TILE / 2)
    # Adiciona o deslocamento da altura (z)
    iso_y -= grid_z * ALTURA_BLOCO
    return iso_x, iso_y


def gerar_dataset():
    """
    Função principal que gera todas as imagens do dataset.
    """
    # Cria o diretório de saída se ele não existir
    if not os.path.exists(DIRETORIO_SAIDA):
        os.makedirs(DIRETORIO_SAIDA)
        print(f"Diretório '{DIRETORIO_SAIDA}' criado.")

    print(f"Gerando {NUMERO_DE_IMAGENS} imagens...")

    for i in range(NUMERO_DE_IMAGENS):
        # Cria uma nova imagem em branco
        img = Image.new('RGB', (LARGURA_IMG, ALTURA_IMG), COR_FUNDO)
        draw = ImageDraw.Draw(img)

        # Centro da imagem para começar a desenhar
        centro_x = LARGURA_IMG / 2
        centro_y = ALTURA_IMG / 1.4  # Começar um pouco mais para cima

        # Define a quantidade de blocos para esta imagem
        num_blocos = random.randint(1, MAX_BLOCOS)
        
        blocos_para_desenhar = []

        # Gera posições aleatórias para os blocos
        while len(blocos_para_desenhar) < num_blocos:
            # Sorteia uma posição na grade
            grid_x = random.randint(-2, 2)
            grid_y = random.randint(-2, 2)

            # Conta quantos blocos já existem naquela posição para empilhar
            grid_z = sum(1 for gx, gy, _ in blocos_para_desenhar if gx == grid_x and gy == grid_y)

            blocos_para_desenhar.append((grid_x, grid_y, grid_z))

        # Ordena os blocos para desenhar corretamente (de trás para frente, de baixo para cima)
        blocos_para_desenhar.sort(key=lambda p: (p[0] + p[1], p[2]))

        # Desenha cada bloco
        for gx, gy, gz in blocos_para_desenhar:
            iso_x, iso_y = converter_grid_para_iso(gx, gy, gz)

            # Centraliza o desenho na imagem
            pos_x_tela = centro_x + iso_x
            pos_y_tela = centro_y + iso_y

            desenhar_tijolo_isometrico(draw, pos_x_tela, pos_y_tela, random.choice(CORES))

        # Salva a imagem
        nome_arquivo = f"tijolo_{i + 1:04d}_{num_blocos:03d}.png"
        caminho_completo = os.path.join(DIRETORIO_SAIDA, nome_arquivo)
        img.save(caminho_completo)

    print(f"\nConcluído! {NUMERO_DE_IMAGENS} imagens foram salvas em '{DIRETORIO_SAIDA}'.")


# --- Executa o gerador ---
if __name__ == "__main__":
    gerar_dataset()