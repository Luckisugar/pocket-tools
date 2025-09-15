import os
import random
from PIL import Image, ImageDraw

print("✅ Script started, generating images...")


# --- Configurações ---
LARGURA_IMG = 300
ALTURA_IMG = 400
COR_FUNDO = (240, 240, 240)  # Cinza claro neutro
DIRETORIO_SAIDA = "dataset_tijolos_direita" # Novo diretório
NUMERO_DE_IMAGENS = 2000  # Quantas imagens você quer gerar
MAX_BLOCOS = 120  # Número máximo de blocos por imagem

# --- Dimensões do Bloco Isométrico ---
LARGURA_TILE = 32
ALTURA_TILE = 16
ALTURA_BLOCO = 20

# --- Cores dos Tijolos ---
CORES = [
    (188, 79, 79),  # Vermelho-tijolo
]

def desenhar_furos_na_face_direita(draw, x, y, cor_face):
    """Desenha 6 furos na face direita do bloco."""
    # Cor dos furos (mais escura que a face)
    cor_furo = tuple(int(c * 0.5) for c in cor_face)
    outline_furo = tuple(int(c * 0.4) for c in cor_face)

    # Parâmetros dos furos
    raio_x_furo = LARGURA_TILE / 15
    raio_y_furo = ALTURA_TILE / 15

    # Vetores que definem a face direita
    meia_largura = LARGURA_TILE / 2
    meia_altura = ALTURA_TILE / 2
    p_topo_esquerdo_face = (x, y + meia_altura)
    
    # Vetor ao longo da "largura" da face
    vetor_u = (meia_largura, -meia_altura)
    # Vetor ao longo da "altura" da face
    vetor_v = (0, ALTURA_BLOCO)

    # Posições para os centros dos furos (2 colunas, 3 linhas)
    posicoes_u = [1/3, 2/3]
    posicoes_v = [1/4, 2/4, 3/4]

    for u in posicoes_u:
        for v in posicoes_v:
            # Calcula o centro do furo
            centro_x = p_topo_esquerdo_face[0] + u * vetor_u[0]
            centro_y = p_topo_esquerdo_face[1] + u * vetor_u[1] + v * vetor_v[1]

            # Define a caixa delimitadora da elipse
            bbox = [
                (centro_x - raio_x_furo, centro_y - raio_y_furo),
                (centro_x + raio_x_furo, centro_y + raio_y_furo)
            ]
            
            # Desenha o furo
            draw.ellipse(bbox, fill=cor_furo, outline=outline_furo)


def desenhar_tijolo_isometrico(draw, x, y, cor):
    """Desenha um único tijolo isométrico."""
    cor_clara = tuple(min(255, int(c * 1.2)) for c in cor)
    cor_escura = tuple(int(c * 0.7) for c in cor)
    cor_direita = cor

    meia_largura = LARGURA_TILE / 2
    meia_altura = ALTURA_TILE / 2

    topo = [
        (x, y - meia_altura), (x + meia_largura, y),
        (x, y + meia_altura), (x - meia_largura, y)
    ]
    face_esquerda = [
        (x - meia_largura, y), (x, y + meia_altura),
        (x, y + meia_altura + ALTURA_BLOCO), (x - meia_largura, y + ALTURA_BLOCO)
    ]
    face_direita = [
        (x + meia_largura, y), (x, y + meia_altura),
        (x, y + meia_altura + ALTURA_BLOCO), (x + meia_largura, y + ALTURA_BLOCO)
    ]

    draw.polygon(topo, fill=cor_clara, outline=(50, 50, 50))
    draw.polygon(face_esquerda, fill=cor_escura, outline=(50, 50, 50))
    draw.polygon(face_direita, fill=cor_direita, outline=(50, 50, 50))
    
    # Desenha os furos na face direita
    desenhar_furos_na_face_direita(draw, x, y, cor_direita)


def converter_grid_para_iso(grid_x, grid_y, grid_z=0):
    iso_x = (grid_x - grid_y) * (LARGURA_TILE / 2)
    iso_y = (grid_x + grid_y) * (ALTURA_TILE / 2)
    iso_y -= grid_z * ALTURA_BLOCO
    return iso_x, iso_y


def gerar_dataset():
    if not os.path.exists(DIRETORIO_SAIDA):
        os.makedirs(DIRETORIO_SAIDA)
        print(f"Diretório '{DIRETORIO_SAIDA}' criado.")

    print(f"Gerando {NUMERO_DE_IMAGENS} imagens...")
    for i in range(NUMERO_DE_IMAGENS):
        img = Image.new('RGB', (LARGURA_IMG, ALTURA_IMG), COR_FUNDO)
        draw = ImageDraw.Draw(img)
        centro_x = LARGURA_IMG / 2
        centro_y = ALTURA_IMG / 1.4
        num_blocos = random.randint(1, MAX_BLOCOS)
        blocos_para_desenhar = []

        while len(blocos_para_desenhar) < num_blocos:
            grid_x = random.randint(-2, 2)
            grid_y = random.randint(-2, 2)
            grid_z = sum(1 for gx, gy, _ in blocos_para_desenhar if gx == grid_x and gy == grid_y)
            blocos_para_desenhar.append((grid_x, grid_y, grid_z))

        blocos_para_desenhar.sort(key=lambda p: (p[0] + p[1], p[2]))

        for gx, gy, gz in blocos_para_desenhar:
            iso_x, iso_y = converter_grid_para_iso(gx, gy, gz)
            pos_x_tela = centro_x + iso_x
            pos_y_tela = centro_y + iso_y
            desenhar_tijolo_isometrico(draw, pos_x_tela, pos_y_tela, random.choice(CORES))

        nome_arquivo = f"tijolo_direita_{i + 1:04d}_{num_blocos:03d}.png"
        caminho_completo = os.path.join(DIRETORIO_SAIDA, nome_arquivo)
        img.save(caminho_completo)
    print(f"\nConcluído! {NUMERO_DE_IMAGENS} imagens foram salvas em '{DIRETORIO_SAIDA}'.")


if __name__ == "__main__":
    gerar_dataset()