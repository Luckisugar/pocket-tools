import os
import random
import math
from PIL import Image, ImageDraw

print("✅ Script started, generating new cinder blocks...")


# --- Configurações ---
LARGURA_IMG = 600
ALTURA_IMG = 600
# Cores para o fundo em gradiente
COR_GRADIENTE_INICIO = (40, 40, 50)  # Cinza-azulado escuro
COR_GRADIENTE_FIM = (80, 90, 100) # Cinza-azulado claro
DIRETORIO_SAIDA = "dataset_tijolos_cimento"
NUMERO_DE_IMAGENS = 2000  # Quantas imagens você quer gerar
MAX_BLOCOS = 70

# --- Dimensões do Bloco Isométrico (Retangular) ---
LARGURA_BLOCO = 80         # Largura visual do bloco (lado a lado)
PROFUNDIDADE_BLOCO = 40    # Profundidade visual do bloco
ALTURA_BLOCO = 40          # Altura visual de cada bloco

# --- Cores dos Blocos de Concreto ---
COR_BASE_BLOCO = (180, 180, 180) # Cinza claro base

def desenhar_fundo_gradiente(draw, largura, altura, cor_inicio, cor_fim):
    """Desenha um gradiente linear vertical no fundo da imagem."""
    r1, g1, b1 = cor_inicio
    r2, g2, b2 = cor_fim
    for y in range(altura):
        r = int(r1 + (r2 - r1) * y / altura)
        g = int(g1 + (g2 - g1) * y / altura)
        b = int(b1 + (b2 - b1) * y / altura)
        draw.line([(0, y), (largura, y)], fill=(r, g, b))

def adicionar_textura(draw, polygon, cor_base, n_pontos=70):
    """Adiciona um ruído sutil a uma face do polígono para parecer concreto."""
    min_x = min(p[0] for p in polygon)
    max_x = max(p[0] for p in polygon)
    min_y = min(p[1] for p in polygon)
    max_y = max(p[1] for p in polygon)

    mask_image = Image.new('L', (LARGURA_IMG, ALTURA_IMG), 0)
    ImageDraw.Draw(mask_image).polygon(polygon, fill=255)

    for _ in range(n_pontos):
        px, py = random.uniform(min_x, max_x), random.uniform(min_y, max_y)
        try:
            if mask_image.getpixel((int(px), int(py))) > 0:
                var = random.randint(-15, 15)
                cor_textura = tuple(max(0, min(255, c + var)) for c in cor_base)
                draw.point((px, py), fill=cor_textura)
        except IndexError:
            continue

def desenhar_bloco_de_concreto(draw, x, y, cor_base):
    """Desenha um bloco de concreto isométrico retangular e detalhado."""
    # --- Paleta de cores ---
    cor_topo = tuple(min(255, int(c * 1.1)) for c in cor_base)
    cor_direita = cor_base
    cor_esquerda = tuple(int(c * 0.85) for c in cor_base)
    cor_contorno = tuple(int(c * 0.7) for c in cor_base)
    cor_furo_topo = tuple(int(c * 0.75) for c in cor_base)
    cor_furo_sombra = tuple(int(c * 0.6) for c in cor_base)

    # --- Geometria do Bloco ---
    meia_largura = LARGURA_BLOCO / 2
    meia_profundidade_iso = PROFUNDIDADE_BLOCO / 4
    
    # --- Vértices das Faces Principais ---
    p_topo_frente = (x, y + meia_profundidade_iso)
    p_topo_direita = (x + meia_largura, y)
    p_topo_tras = (x, y - meia_profundidade_iso)
    p_topo_esquerda = (x - meia_largura, y)
    
    face_topo = [p_topo_esquerda, p_topo_tras, p_topo_direita, p_topo_frente]
    face_esquerda = [p_topo_esquerda, p_topo_frente, (p_topo_frente[0], p_topo_frente[1] + ALTURA_BLOCO), (p_topo_esquerda[0], p_topo_esquerda[1] + ALTURA_BLOCO)]
    face_direita = [p_topo_direita, p_topo_frente, (p_topo_frente[0], p_topo_frente[1] + ALTURA_BLOCO), (p_topo_direita[0], p_topo_direita[1] + ALTURA_BLOCO)]

    # --- Desenha as Faces e Texturas ---
    draw.polygon(face_topo, fill=cor_topo, outline=cor_contorno)
    adicionar_textura(draw, face_topo, cor_topo)
    draw.polygon(face_esquerda, fill=cor_esquerda, outline=cor_contorno)
    adicionar_textura(draw, face_esquerda, cor_esquerda)
    draw.polygon(face_direita, fill=cor_direita, outline=cor_contorno)
    adicionar_textura(draw, face_direita, cor_direita)

    # --- Vetores e Pontos para os Furos (LÓGICA CORRIGIDA) ---
    # Vetores que definem a perspectiva da face superior, a partir do ponto de trás
    vec_L = (p_topo_esquerda[0] - p_topo_tras[0], p_topo_esquerda[1] - p_topo_tras[1])
    vec_R = (p_topo_direita[0] - p_topo_tras[0], p_topo_direita[1] - p_topo_tras[1])

    # Parâmetros dos furos como frações
    wall_frac = 0.15 # Espessura da parede externa
    center_frac = 0.12 # Espessura da parede central

    # Função auxiliar para calcular pontos na face do topo
    def get_topo_point(u, v):
        # P = P_origem + u * Vetor1 + v * Vetor2
        px = p_topo_tras[0] + u * vec_L[0] + v * vec_R[0]
        py = p_topo_tras[1] + u * vec_L[1] + v * vec_R[1]
        return (px, py)

    # Vértices do Furo 1 (Esquerda)
    f1_p1 = get_topo_point(wall_frac, wall_frac)
    f1_p2 = get_topo_point(wall_frac, 1 - wall_frac)
    f1_p3 = get_topo_point(0.5 - center_frac / 2, 1 - wall_frac)
    f1_p4 = get_topo_point(0.5 - center_frac / 2, wall_frac)
    furo1 = [f1_p1, f1_p4, f1_p3, f1_p2]
    
    # Vértices do Furo 2 (Direita)
    f2_p1 = get_topo_point(0.5 + center_frac / 2, wall_frac)
    f2_p2 = get_topo_point(0.5 + center_frac / 2, 1 - wall_frac)
    f2_p3 = get_topo_point(1 - wall_frac, 1 - wall_frac)
    f2_p4 = get_topo_point(1 - wall_frac, wall_frac)
    furo2 = [f2_p1, f2_p4, f2_p3, f2_p2]

    draw.polygon(furo1, fill=cor_furo_topo)
    draw.polygon(furo2, fill=cor_furo_topo)

    # Sombra interna para profundidade
    draw.line([f1_p1, f1_p2], fill=cor_furo_sombra, width=2)
    draw.line([f1_p1, f1_p4], fill=cor_furo_sombra, width=2)
    draw.line([f2_p1, f2_p2], fill=cor_furo_sombra, width=2)
    draw.line([f2_p4, f2_p1], fill=cor_furo_sombra, width=2)


def converter_grid_para_iso(grid_x, grid_y, grid_z=0):
    """Converte coordenadas de grid para coordenadas de tela isométricas."""
    iso_x = (grid_x - grid_y) * (LARGURA_BLOCO / 2)
    iso_y = (grid_x + grid_y) * (PROFUNDIDADE_BLOCO / 4)
    iso_y -= grid_z * ALTURA_BLOCO
    return iso_x, iso_y

def gerar_dataset():
    if not os.path.exists(DIRETORIO_SAIDA):
        os.makedirs(DIRETORIO_SAIDA)
        print(f"Diretório '{DIRETORIO_SAIDA}' criado.")

    print(f"Gerando {NUMERO_DE_IMAGENS} imagens...")
    for i in range(NUMERO_DE_IMAGENS):
        img = Image.new('RGB', (LARGURA_IMG, ALTURA_IMG))
        draw = ImageDraw.Draw(img)

        desenhar_fundo_gradiente(draw, LARGURA_IMG, ALTURA_IMG, COR_GRADIENTE_INICIO, COR_GRADIENTE_FIM)

        centro_x = LARGURA_IMG / 2
        centro_y = ALTURA_IMG - 100

        num_blocos = random.randint(5, MAX_BLOCOS)
        blocos_para_desenhar = []

        while len(blocos_para_desenhar) < num_blocos:
            grid_x = random.randint(-3, 3)
            grid_y = random.randint(-3, 3)
            grid_z = sum(1 for gx, gy, _ in blocos_para_desenhar if gx == grid_x and gy == grid_y)
            if grid_z < 6:
                blocos_para_desenhar.append((grid_x, grid_y, grid_z))
            else:
                continue

        blocos_para_desenhar.sort(key=lambda p: (p[0] + p[1], p[2]))

        for gx, gy, gz in blocos_para_desenhar:
            iso_x, iso_y = converter_grid_para_iso(gx, gy, gz)
            pos_x_tela = centro_x + iso_x
            pos_y_tela = centro_y + iso_y
            desenhar_bloco_de_concreto(draw, pos_x_tela, pos_y_tela, COR_BASE_BLOCO)

        nome_arquivo = f"cinder_block_v3_{i + 1:04d}.png"
        caminho_completo = os.path.join(DIRETORIO_SAIDA, nome_arquivo)
        img.save(caminho_completo)
        if (i+1) % 10 == 0:
            print(f"  ... {i+1}/{NUMERO_DE_IMAGENS} imagens geradas.")

    print(f"\nConcluído! {NUMERO_DE_IMAGENS} imagens salvas em '{DIRETORIO_SAIDA}'.")

if __name__ == "__main__":
    gerar_dataset()