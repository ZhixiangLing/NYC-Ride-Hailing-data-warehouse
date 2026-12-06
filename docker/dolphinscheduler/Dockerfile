FROM apache/dolphinscheduler-standalone-server:3.2.2

# 1. 从 hadoop 镜像拷贝 Spark（连同里面的 spark-defaults.conf）
COPY --from=tlc-hadoop:1.0 /opt/spark /opt/spark

# 2. 拷贝 Java 11
COPY --from=tlc-hadoop:1.0 /opt/java/openjdk /opt/java11

# 3. 拷贝 Hadoop 客户端配置
COPY --from=tlc-hadoop:1.0 /opt/hadoop/etc/hadoop/core-site.xml /opt/hadoop-conf/
COPY --from=tlc-hadoop:1.0 /opt/hadoop/etc/hadoop/yarn-site.xml /opt/hadoop-conf/

# 4. 告诉 Spark 用哪个 Java、去哪找 Hadoop 配置
RUN echo 'export JAVA_HOME=/opt/java11' >> /opt/spark/conf/spark-env.sh && \
    echo 'export HADOOP_CONF_DIR=/opt/hadoop-conf' >> /opt/spark/conf/spark-env.sh