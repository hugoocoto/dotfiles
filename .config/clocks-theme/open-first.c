#define _GNU_SOURCE
#include <dlfcn.h>
#include <gtk/gtk.h>
#include <string.h>

static GtkWidget *find_by_type(GtkWidget *root, const char *type_name) {
    if (!root)
        return NULL;
    if (strcmp(G_OBJECT_TYPE_NAME(root), type_name) == 0)
        return root;
    for (GtkWidget *c = gtk_widget_get_first_child(root); c;
         c = gtk_widget_get_next_sibling(c)) {
        GtkWidget *hit = find_by_type(c, type_name);
        if (hit)
            return hit;
    }
    return NULL;
}

typedef struct {
    GtkWidget *win;
    int attempts;
} OpenCtx;

static gboolean try_open_first(gpointer data);

static gboolean retry_open_first(gpointer data) {
    return try_open_first(data);
}

static gboolean try_open_first(gpointer data) {
    OpenCtx *ctx = data;
    if (!gtk_widget_get_visible(ctx->win)) {
        g_object_unref(ctx->win);
        g_free(ctx);
        return G_SOURCE_REMOVE;
    }

    GtkWidget *world = find_by_type(ctx->win, "ClocksWorldFace");
    GtkWidget *lb = world ? find_by_type(world, "GtkListBox") : NULL;
    if (lb) {
        GtkListBoxRow *row = gtk_list_box_get_row_at_index(GTK_LIST_BOX(lb), 0);
        if (row) {
            g_signal_emit_by_name(lb, "row-activated", row);
            g_object_unref(ctx->win);
            g_free(ctx);
            return G_SOURCE_REMOVE;
        }
    }

    if (ctx->attempts == 0) {
        ctx->attempts = 1;
        g_timeout_add(30, retry_open_first, ctx);
        return G_SOURCE_REMOVE;
    }
    if (++ctx->attempts < 20)
        return G_SOURCE_CONTINUE;

    g_object_unref(ctx->win);
    g_free(ctx);
    return G_SOURCE_REMOVE;
}

void gtk_window_present(GtkWindow *window) {
    static void (*real_present)(GtkWindow *) = NULL;
    if (!real_present)
        real_present = dlsym(RTLD_NEXT, "gtk_window_present");
    if (real_present)
        real_present(window);

    if (window && strcmp(G_OBJECT_TYPE_NAME(window), "ClocksWindow") == 0 &&
        !g_object_get_data(G_OBJECT(window), "clocks-auto-opened")) {
        g_object_set_data(G_OBJECT(window), "clocks-auto-opened", GINT_TO_POINTER(1));
        OpenCtx *ctx = g_new0(OpenCtx, 1);
        ctx->win = g_object_ref(GTK_WIDGET(window));
        g_idle_add(try_open_first, ctx);
    }
}
