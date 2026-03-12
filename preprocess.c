#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <time.h>

#define MAX_LINE 1024
#define MAX_ROWS 1024
#define NUM_FEATURES 25
#define TRAIN_FRACTION 0.8

const char *INPUT_FILE = "Heart_disease_cleveland_new.csv";
const char *XTRAIN_FILE = "X_train.bin";
const char *YTRAIN_FILE = "y_train.bin";
const char *XTEST_FILE  = "X_test.bin";
const char *YTEST_FILE  = "y_test.bin";

typedef struct { double f[NUM_FEATURES]; } Row;

Row data[MAX_ROWS];
double targets[MAX_ROWS];
int n_rows = 0;

Row X_train[MAX_ROWS], X_test[MAX_ROWS];
double y_train[MAX_ROWS], y_test[MAX_ROWS];
int n_train = 0, n_test = 0;

double parse_double(const char *s) {
    if(!s || *s=='\0') return NAN;
    char *e; double v = strtod(s,&e);
    return (e==s)?NAN:v;
}

void read_csv() {
    FILE *f = fopen(INPUT_FILE,"r");
    if(!f) exit(1);

    char line[MAX_LINE];
    fgets(line,sizeof(line),f);

    while(fgets(line,sizeof(line),f)) {
        char *tok[20]; int i=0;
        char *p = strtok(line,",\n\r");
        while(p && i<20) tok[i++] = p, p=strtok(NULL,",\n\r");
        if(i<14) continue;

        Row r; for(int j=0;j<NUM_FEATURES;j++) r.f[j]=NAN;
        int idx = 0;

        double age = parse_double(tok[0]);
        r.f[idx++] = age;

        double sex = parse_double(tok[1]);
        r.f[idx++] = (sex==0);
        r.f[idx++] = (sex==1);

        double cp = parse_double(tok[2]);
        for(int k=0;k<4;k++) r.f[idx++] = (cp==k);

        double trestbps = parse_double(tok[3]);
        r.f[idx++] = trestbps;

        double chol = parse_double(tok[4]);
        r.f[idx++] = chol;

        double fbs = parse_double(tok[5]);
        r.f[idx++] = fbs;

        double recg = parse_double(tok[6]);
        for(int k=0;k<3;k++) r.f[idx++] = (recg==k);

        double thalach = parse_double(tok[7]);
        r.f[idx++] = thalach;

        double exang = parse_double(tok[8]);
        r.f[idx++] = exang;

        double oldpeak = parse_double(tok[9]);
        r.f[idx++] = oldpeak;

        double slope = parse_double(tok[10]);
        for(int k=0;k<3;k++) r.f[idx++] = (slope==k);

        double ca = parse_double(tok[11]);
        r.f[idx++] = ca;

        double thal = parse_double(tok[12]);
        for(int k=0;k<3;k++) r.f[idx++] = (thal==k);

        r.f[idx++] = (age > 0) ? trestbps / age : 0.0;
        r.f[idx++] = (age > 0) ? oldpeak / age  : 0.0;

        double y = parse_double(tok[13]);

        int bad=0;
        for(int j=0;j<NUM_FEATURES;j++) if(isnan(r.f[j])) bad=1;
        if(isnan(y) || bad) continue;

        data[n_rows] = r;
        targets[n_rows++] = y;
    }
    fclose(f);
}

void normalize_minmax() {
    int numeric_idx[] = {
        0,   // age
        6,   // trestbps
        7,   // chol
        10,  // fbs
        13,  // thalach
        14,  // exang
        15,  // oldpeak
        18,  // ca
        23,  // trestbpsPerAge
        24   // oldpeakPerAge
    };
    int n_numeric = 10;

    for(int j=0;j<n_numeric;j++) {
        int idx = numeric_idx[j];
        double min=data[0].f[idx], max=data[0].f[idx];
        for(int i=1;i<n_rows;i++) {
            if(data[i].f[idx]<min) min=data[i].f[idx];
            if(data[i].f[idx]>max) max=data[i].f[idx];
        }
        double range = (max-min<1e-12)?1.0:(max-min);
        for(int i=0;i<n_rows;i++)
            data[i].f[idx]=(data[i].f[idx]-min)/range;
    }
}

void shuffle() {
    srand((unsigned)time(NULL));
    for(int i=n_rows-1; i>0; i--) {
        int j=rand()%(i+1);
        Row tr=data[i]; data[i]=data[j]; data[j]=tr;
        double ty=targets[i]; targets[i]=targets[j]; targets[j]=ty;
    }
}

void split() {
    n_train = (int)(n_rows * TRAIN_FRACTION);
    n_test = n_rows - n_train;
    for(int i=0;i<n_rows;i++) {
        if(i<n_train) {
            X_train[i]=data[i];
            y_train[i]=targets[i];
        } else {
            X_test[i-n_train]=data[i];
            y_test[i-n_train]=targets[i];
        }
    }
}

void save_bin(const char *f, void *buf, size_t sz, int n) {
    FILE *fp=fopen(f,"wb");
    fwrite(buf,sz,n,fp);
    fclose(fp);
}

int main() {
    read_csv();
    normalize_minmax();
    shuffle();
    split();

    printf("Processed %d rows: train=%d, test=%d, features=%d\n",
           n_rows, n_train, n_test, NUM_FEATURES);

    save_bin(XTRAIN_FILE, X_train, sizeof(Row), n_train);
    save_bin(YTRAIN_FILE, y_train, sizeof(double), n_train);
    save_bin(XTEST_FILE,  X_test,  sizeof(Row), n_test);
    save_bin(YTEST_FILE,  y_test,  sizeof(double), n_test);

    return 0;
}
