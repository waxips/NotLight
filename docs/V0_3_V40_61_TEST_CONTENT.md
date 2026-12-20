# Content Transformations — manual test fixtures

Copy the contents of each fenced block separately, without the outer fence, to the board. Try Ctrl+V and Ctrl+Shift+V. Test extraction, deselection, layouts, cancellation, application, Undo/Redo, save and reopen. The source should remain unchanged. Actual MiTeX compatibility with every complex expression is part of the manual test.

## Table 1: mathematical expressions, formatting and opaque code

````markdown
| Свойство | Формула | Комментарий |
|:---|:---:|---|
| **Модуль** | $|x|$ | ==Неотрицателен== |
| Дискриминант | $D=b^2-4ac$ | **Если $D>0$, два корня** |
| Корни | $x_{1,2}=\frac{-b\pm\sqrt D}{2a}$ | *При $a\ne0$ и $D\ge0$* |
| Матрица | $\begin{pmatrix}1&2\\3&4\end{pmatrix}$ | Два столбца |
| Повтор | $|x|$ | Проверка дубликатов |
| Буквальный код | `a|b` | Не формула |
| Линия | A \| B | Не разделитель |
````

Expected: one table, four distinct formula expressions in formula cells plus D>0, a\ne0 and D\ge0 in prose cells, no code-block extraction.

## Table 2: CSV alternative (explicit format selection)

```csv
"Название","Формула","Описание"
"Нормальное ускорение","$a_n=v^2/r$","Скорость, радиус"
"Сумма","$\sum_{k=1}^{n}k$","Выражение с индексом"
"Код","`x,y`","Запятая внутри значения"
```

Expected: choose Table in special paste; quotes and commas inside cells remain content.

## Document 1: physics, nested table and program code

````markdown
# Равноускоренное движение

**Скорость $v(t)$ и положение $s(t)$ связаны производной.**

$$v(t)=v_0+a_0t$$

$$s(t)=s_0+v_0t+\frac{a_0t^2}{2}$$

| Величина | Формула | Примечание |
|---|:---:|---|
| Скорость | $v(t)=v_0+a_0t$ | Повтор формулы |
| Ускорение | $a(t)=a_0$ | ==Постоянно== |
| Путь | $s(t)-s_0$ | При отсутствии смены направления |

## Модель

```python
def position(t, s0=0, v0=3, a0=2):
    return s0 + v0*t + a0*t**2 / 2

print(position(4))  # $not_math$ stays code
```

> *Проверка:* при $t=0$ положение равно $s_0$.
````

## Document 2: two tables, fenced languages and mathematical blocks

````markdown
# Линейная алгебра

## Матрицы

$$A=\begin{pmatrix}2&1\\1&2\end{pmatrix}$$

| Свойство | Значение |
|---|:---:|
| Определитель | $\det A=3$ |
| След | $\mathrm{tr}(A)=4$ |
| Собственные значения | $\lambda_1=1,\lambda_2=3$ |

## Алгоритм

```python
A = [[2, 1], [1, 2]]
def det2(a):
    return a[0][0]*a[1][1] - a[0][1]*a[1][0]
```

```gdscript
func determinant(a: Vector2, b: Vector2) -> float:
    return a.x * b.y - a.y * b.x
```

| Проверка | Результат |
|---|---|
| **Определитель $\det A=3$** | ==Верно== |
| `a|b` | Буквальный код |
| $A$ | Матрица |

**Вывод:** $\det A\ne0$, поэтому матрица обратима.
````

Expected: two independent tables, two independent code documents, distinct mathematical expressions including table cells; inline code remains in source. Test combined extraction with a selection of proposals.
